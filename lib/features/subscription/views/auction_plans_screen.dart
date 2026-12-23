import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/design_system/templates/app_layout.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/storage/secure_storage_service.dart';
import '../../../core/storage/storage_keys.dart';
import '../../auction/controllers/auction_controller.dart';
import '../../payment/controllers/payment_controller.dart';
import '../models/plan_addon.dart';
import '../models/subscription_plan.dart';
import '../models/user_subscription.dart';
import '../services/plan_addon_gate.dart';
import '../services/subscription_guard_service.dart';
import '../services/subscription_service.dart';
import '../../festive/festive_decor.dart';
import '../../festive/festive_night.dart';

// For a user with no auction access: every way in, on one full screen that fits without scrolling.
//   - each auction access plan (SUBT001), with what it opens: Live Bidding always; Approved Vehicles and Insurance
//     Salvage included, sold as an add-on (tick it, price added), or not offered;
//   - the refundable deposit (SUBT008): opens Live Bidding only.
// Paying buys the picked plan with its ticked add-ons (or the deposit) in one PayU payment.

/// The add-on modules, in the order they are shown.
const auctionAddonCodes = [
  PlanAddonCode.approvedVehicles,
  PlanAddonCode.salvageAuction,
];

/// Whether [plan] opens [addonCode] at all (included, or sold as an add-on).
bool planOffers(SubscriptionPlan plan, String addonCode) {
  final a = plan.addon(addonCode);
  return a != null && (a.isIncluded || a.isPaid);
}

/// Plans that open [focus] first (keeping the admin's order otherwise); all plans when [focus] is null.
List<SubscriptionPlan> orderPlansFor(
  List<SubscriptionPlan> plans,
  String? focus,
) {
  if (focus == null) return List.of(plans);
  return [
    ...plans.where((p) => planOffers(p, focus)),
    ...plans.where((p) => !planOffers(p, focus)),
  ];
}

/// Plan price plus the ticked add-ons the plan sells.
double planTotal(SubscriptionPlan plan, Set<String> picked) =>
    plan.price +
    plan.paidAddons
        .where((a) => picked.contains(a.addonCode))
        .fold<double>(0, (s, a) => s + a.price);

/// Opens the screen. [focus]: the module tapped (an add-on code), ticked wherever it is sold and its plans first;
/// null for Live Bidding. True once a plan or deposit is paid (access cache refreshed).
Future<bool> showAuctionPlans({String? focus}) async {
  // One at a time: a second tap while the screen opens does nothing.
  if (_open) return false;
  _open = true;
  final _Choice? choice;
  try {
    choice = await Get.to<_Choice>(() => AuctionPlansScreen(focus: focus));
  } finally {
    _open = false;
  }
  if (choice == null) return false;
  return _pay(choice.plan, choice.addons);
}

var _open = false;

class _Choice {
  final SubscriptionPlan plan;
  final List<String> addons;
  const _Choice({required this.plan, this.addons = const []});
}

bool _isDeposit(SubscriptionPlan p) =>
    p.typeCode == SubscriptionTypeCode.auctionDeposit;

/// Pays for [plan] with the ticked [addons] through PayU; true once PayU reports success and the server has recorded
/// it (which is what activates the plan and add-ons). Tests swap it for a fake gateway: PayU can't run there.
@visibleForTesting
Future<bool> Function(SubscriptionPlan plan, List<String> addons)
auctionCheckout = _payU;

/// Pays, then reloads the access cache so the locked modules open straight away.
Future<bool> _pay(SubscriptionPlan plan, List<String> addons) async {
  if (!await auctionCheckout(plan, addons)) return false;
  await SubscriptionGuardService.to.invalidateAndReload();
  CustomSnackbar.show(
    message: _isDeposit(plan)
        ? appL10n.auctionDepActivated
        : appL10n.auctionAccessActivated,
    type: SnackbarType.success,
  );
  return true;
}

Future<bool> _payU(SubscriptionPlan plan, List<String> addons) async {
  final userId = await SecureStorageService.to.read(StorageKeys.userId) ?? '';
  final pc = Get.put(PaymentController());
  pc.reset();
  var paid = false;
  pc.onSuccess = (data, callback) => paid = true;
  pc.onFailure = (message, callback) => CustomSnackbar.show(
    message: appL10n.profSubPaymentFailedMsg(message),
    type: SnackbarType.error,
  );
  pc.onCancelled = () => CustomSnackbar.show(
    message: appL10n.youCancelledPayment,
    type: SnackbarType.warning,
  );
  final ok = await pc.initiatePayment(
    userId: userId,
    planCode: plan.planCode,
    forPayment: planTotal(plan, addons.toSet()),
    addons: addons.isEmpty ? null : addons,
  );
  return ok && paid;
}

class AuctionPlansScreen extends StatefulWidget {
  final String? focus;

  /// Plans and deposit plans to show instead of loading them (tests).
  final List<SubscriptionPlan>? plans;
  final List<SubscriptionPlan> deposits;

  const AuctionPlansScreen({
    super.key,
    this.focus,
    this.plans,
    this.deposits = const [],
  });

  @override
  State<AuctionPlansScreen> createState() => _AuctionPlansScreenState();
}

class _AuctionPlansScreenState extends State<AuctionPlansScreen> {
  List<SubscriptionPlan>? _plans;
  List<SubscriptionPlan> _deposits = const [];
  bool _failed = false;
  SubscriptionPlan? _selected;

  /// Ticked add-ons per plan code.
  final Map<String, Set<String>> _picked = {};

  @override
  void initState() {
    super.initState();
    if (widget.plans != null) {
      _setPlans(widget.plans!, widget.deposits);
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final userId =
          await SecureStorageService.to.read(StorageKeys.userId) ?? '';
      final service = SubscriptionService();
      // The deposit is optional: if it can't be loaded, the plans still show.
      final deposits = service
          .fetchPlans(
            userId: userId,
            subscriptionSource: SubscriptionTypeCode.auctionDeposit,
          )
          .then((r) => r.plans)
          .catchError((_) => <SubscriptionPlan>[]);
      final plans = await service.fetchPlans(
        userId: userId,
        subscriptionSource: SubscriptionTypeCode.auction,
      );
      final deps = await deposits;
      if (!mounted) return;
      setState(() => _setPlans(plans.plans, deps));
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _setPlans(List<SubscriptionPlan> plans, List<SubscriptionPlan> deps) {
    final ordered = orderPlansFor(plans, widget.focus);
    _plans = ordered;
    _deposits = deps;
    _selected = deps.isNotEmpty && (widget.focus == null || ordered.isEmpty)
        ? deps.first
        : (ordered.isNotEmpty ? ordered.first : null);
    for (final p in ordered) {
      // Every add-on a plan sells comes ticked (its full package); the user unticks what they don't want.
      _picked[p.planCode] = p.paidAddons.map((a) => a.addonCode).toSet();
    }
    for (final d in deps) {
      _picked[d.planCode] = {};
    }
  }

  void _toggle(SubscriptionPlan plan, String code) {
    setState(() {
      final set = _picked[plan.planCode]!;
      set.contains(code) ? set.remove(code) : set.add(code);
      _selected = plan;
    });
  }

  TextStyle get _text => TextStyle(
    fontFamily: 'Montserrat',
    fontSize: 13.sp,
    color: AppColors.textPrimary,
  );

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final plans = _plans;
    final selected = _selected;
    final total = selected == null
        ? 0.0
        : planTotal(selected, _picked[selected.planCode]!);
    final all = [...?plans, ..._deposits];
    return AppLayout(
      title: l.auctionUnlockTitle,
      showBack: true,
      showBottomNav: false,
      festiveLook: FestiveLook.night,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            key: const Key('auctionPlansTitle'),
            padding: EdgeInsets.fromLTRB(16.w, 10.h, 16.w, 6.h),
            child: FestiveNight(
              builder: (_, night) => Text(
                l.auctionUnlockSubtitle,
                style: _text.copyWith(
                  fontSize: 11.5.sp,
                  color: night ? Colors.white : AppColors.grey600,
                  height: 1.3,
                ),
              ),
            ),
          ),
          Expanded(
            child: plans == null && !_failed
                ? Center(
                    child: FestiveNight(
                      builder: (_, night) => CircularProgressIndicator(
                        color: night ? Colors.white : null,
                      ),
                    ),
                  )
                : _failed
                ? _message(l.profSubFailedLoadPlans, retry: true)
                : all.isEmpty
                ? _message(l.auctionUnlockNoPlans)
                // Sized to fit a phone screen; scrolls only if a very small one can't hold them all.
                : SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 8.h),
                    child: Column(
                      children: [
                        for (final d in _deposits) ...[
                          FestiveDress(
                            holly: false,
                            hat: identical(d, selected),
                            child: _depositCard(d),
                          ),
                          SizedBox(height: 10.h),
                        ],
                        for (final p in plans!) ...[
                          FestiveDress(
                            holly: !identical(p, selected),
                            hat: identical(p, selected),
                            child: _planCard(p),
                          ),
                          SizedBox(height: 8.h),
                        ],
                      ],
                    ),
                  ),
          ),
          // Pinned bar: what the picked plan costs, and pay.
          Container(
            padding: EdgeInsets.fromLTRB(
              16.w,
              8.h,
              16.w,
              6.h + MediaQuery.paddingOf(context).bottom,
            ),
            decoration: BoxDecoration(
              color: AppColors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.06),
                  blurRadius: 10,
                  offset: const Offset(0, -3),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (selected != null)
                  // The picked plan and its total, with a compact pay button like the app's other screens.
                  Row(
                    key: const Key('auctionPlansPay'),
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              selected.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: _text.copyWith(
                                fontSize: 11.sp,
                                color: AppColors.grey600,
                              ),
                            ),
                            Text(
                              formatRupees(total),
                              style: _text.copyWith(
                                fontSize: 18.sp,
                                fontWeight: FontWeight.w800,
                                color: _Tier.of(selected).accent,
                              ),
                            ),
                          ],
                        ),
                      ),
                      KeyedSubtree(
                        key: const Key('auctionPlansPayButton'),
                        child: FestiveGoldRim(
                          child: GradientButton.filled(
                            text: _isDeposit(selected)
                                ? l.auctionDepPay
                                : l.profSubPayNow,
                            onPressed: () => Get.back(
                              result: _Choice(
                                plan: selected,
                                addons: _picked[selected.planCode]!.toList(),
                              ),
                            ),
                            height: 36.h,
                            width: 130,
                            fontSize: 15.sp,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                SizedBox(height: 6.h),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _message(String text, {bool retry = false}) => FestiveNightPanel(
    center: true,
    child: Center(
      child: Padding(
        padding: EdgeInsets.all(24.r),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              text,
              textAlign: TextAlign.center,
              style: _text.copyWith(color: AppColors.grey600),
            ),
            if (retry)
              TextButton(onPressed: _load, child: Text(context.l10n.retry)),
          ],
        ),
      ),
    ),
  );

  /// The card frame shared by plans and the deposit: tier icon, name and detail, price, then [chips].
  Widget _card({
    required Key key,
    required SubscriptionPlan plan,
    required String detail,
    required List<Widget> chips,
  }) {
    final tier = _Tier.of(plan);
    final selected = identical(plan, _selected);
    final strike = plan.actualPrice != null && plan.actualPrice! > plan.price
        ? plan.actualPrice
        : null;
    final picked = _picked[plan.planCode]!;
    final extra = planTotal(plan, picked) - plan.price;
    return _withPickedBadge(
      selected: selected,
      child: GestureDetector(
        key: key,
        onTap: () => setState(() => _selected = plan),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: EdgeInsets.fromLTRB(10.w, 8.h, 10.w, 8.h),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14.r),
            color: AppColors.white,
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.grey200,
              width: selected ? 2 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                children: [
                  // Tier badge: gradient circle with the plan's icon; a tick when picked.
                  Container(
                    width: 34.r,
                    height: 34.r,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.lightOrangeBackground,
                    ),
                    child: Icon(
                      tier.icon,
                      color: AppColors.primary,
                      size: 19.r,
                    ),
                  ),
                  SizedBox(width: 9.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          plan.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _text.copyWith(
                            fontSize: 13.5.sp,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          detail,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _text.copyWith(
                            fontSize: 10.5.sp,
                            color: AppColors.grey600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        formatRupees(plan.price + extra),
                        key: Key('auctionPlanTotal_${plan.planCode}'),
                        style: _text.copyWith(
                          fontSize: 15.sp,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      if (extra > 0)
                        Text(
                          '${formatRupees(plan.price)} + ${formatRupees(extra)}',
                          style: _text.copyWith(
                            fontSize: 9.5.sp,
                            color: AppColors.grey600,
                          ),
                        )
                      else if (strike != null)
                        Text(
                          formatRupees(strike),
                          style: _text.copyWith(
                            fontSize: 10.sp,
                            color: AppColors.grey500,
                            decoration: TextDecoration.lineThrough,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              SizedBox(height: 7.h),
              Row(
                children: [
                  for (var i = 0; i < chips.length; i++) ...[
                    if (i > 0) SizedBox(width: 6.w),
                    Expanded(child: chips[i]),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The picked card, deposit or plan alike: the same round tick badge on its top-left corner.
  Widget _withPickedBadge({required bool selected, required Widget child}) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        if (selected)
          Positioned(
            top: -6.r,
            left: -6.r,
            child: IgnorePointer(
              child: Container(
                key: const Key('auctionPickedBadge'),
                width: 24.r,
                height: 24.r,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.primary,
                  border: Border.all(color: Colors.white, width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.25),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Icon(
                  Icons.check_rounded,
                  color: Colors.white,
                  size: 15.r,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _planCard(SubscriptionPlan plan) {
    final picked = _picked[plan.planCode]!;
    final tier = _Tier.of(plan);
    return _card(
      key: Key('auctionPlan_${plan.planCode}'),
      plan: plan,
      detail: plan.metricLabel,
      chips: [
        _chip(
          label: AuctionType.label(AuctionType.live),
          state: _ChipState.included,
        ),
        for (final code in auctionAddonCodes)
          _addonChip(plan, code, picked, tier.accent),
      ],
    );
  }

  /// The refundable deposit, highlighted: a large card in the Vahaan Bazar red gradient with a gold "Most flexible"
  /// ribbon, the bid limit up front, and what it opens (Live Bidding only).
  Widget _depositCard(SubscriptionPlan plan) {
    final l = context.l10n;
    final selected = identical(plan, _selected);
    final limit = int.tryParse(plan.planMetricValue);
    const gold = Color(0xFFFFC94D);
    final white = _text.copyWith(color: Colors.white);
    return _withPickedBadge(
      selected: selected,
      child: GestureDetector(
        key: Key('auctionDeposit_${plan.planCode}'),
        onTap: () => setState(() => _selected = plan),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18.r),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [AppColors.ctaGradientStart, AppColors.ctaGradientEnd],
            ),
            border: Border.all(
              color: selected ? gold : Colors.transparent,
              width: 2.2,
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.primary.withValues(
                  alpha: selected ? 0.45 : 0.25,
                ),
                blurRadius: selected ? 18 : 10,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Stack(
            children: [
              // Soft light circles for depth.
              Positioned(
                right: -30.r,
                top: -40.r,
                child: Container(
                  width: 130.r,
                  height: 130.r,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.07),
                  ),
                ),
              ),
              Positioned(
                left: -20.r,
                bottom: -50.r,
                child: Container(
                  width: 110.r,
                  height: 110.r,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.05),
                  ),
                ),
              ),
              // "Most flexible" ribbon.
              Positioned(
                right: 0,
                top: 0,
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: 10.w,
                    vertical: 4.h,
                  ),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFFFD976), Color(0xFFE8A400)],
                    ),
                    borderRadius: BorderRadius.only(
                      topRight: Radius.circular(16.r),
                      bottomLeft: Radius.circular(12.r),
                    ),
                  ),
                  child: Text(
                    l.auctionDepBestFor.toUpperCase(),
                    style: _text.copyWith(
                      fontSize: 9.5.sp,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                      color: AppColors.primaryDark,
                    ),
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(12.w, 22.h, 12.w, 10.h),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 38.r,
                          height: 38.r,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withValues(alpha: 0.16),
                            border: Border.all(
                              color: gold.withValues(alpha: 0.7),
                            ),
                          ),
                          child: Icon(
                            Icons.account_balance_wallet_rounded,
                            color: gold,
                            size: 20.r,
                          ),
                        ),
                        SizedBox(width: 10.w),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                plan.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: white.copyWith(
                                  fontSize: 14.5.sp,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                '${l.auctionDepRefundable} · ${l.auctionDepAccess}: ${l.auctionDepUntilRefund}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: white.copyWith(
                                  fontSize: 10.5.sp,
                                  color: Colors.white.withValues(alpha: 0.8),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 10.h),
                    // Bid limit and price, side by side.
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 10.w,
                        vertical: 7.h,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.gavel_rounded, color: gold, size: 18.r),
                          SizedBox(width: 6.w),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l.auctionDepBidLimit,
                                  style: white.copyWith(
                                    fontSize: 10.sp,
                                    color: Colors.white.withValues(alpha: 0.8),
                                  ),
                                ),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    limit == null
                                        ? plan.metricLabel
                                        : formatRupees(limit),
                                    style: white.copyWith(
                                      fontSize: 18.sp,
                                      fontWeight: FontWeight.w800,
                                      color: gold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                l.auctionDepDepositLabel,
                                style: white.copyWith(
                                  fontSize: 10.sp,
                                  color: Colors.white.withValues(alpha: 0.8),
                                ),
                              ),
                              Text(
                                formatRupees(plan.price),
                                key: Key('auctionPlanTotal_${plan.planCode}'),
                                style: white.copyWith(
                                  fontSize: 18.sp,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: 8.h),
                    Row(
                      children: [
                        Expanded(
                          child: _darkChip(
                            AuctionType.label(AuctionType.live),
                            l.addonIncluded,
                            on: true,
                          ),
                        ),
                        for (final code in auctionAddonCodes) ...[
                          SizedBox(width: 6.w),
                          Expanded(
                            child: _darkChip(
                              addonName(code),
                              l.addonNotOnPlan,
                              on: false,
                              key: Key('addonNotOnPlan_${plan.planCode}_$code'),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// A module chip on the red deposit card: bright when it opens, faded when it doesn't.
  Widget _darkChip(String label, String status, {required bool on, Key? key}) {
    return Container(
      key: key,
      padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 5.h),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: on ? 0.95 : 0.1),
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(color: Colors.white.withValues(alpha: on ? 1 : 0.2)),
      ),
      child: Row(
        children: [
          Icon(
            on ? Icons.check_circle_rounded : Icons.block_rounded,
            size: 15.r,
            color: on
                ? const Color(0xFF2E7D32)
                : Colors.white.withValues(alpha: 0.55),
          ),
          SizedBox(width: 4.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: _text.copyWith(
                      fontSize: 10.sp,
                      fontWeight: FontWeight.w600,
                      color: on
                          ? AppColors.textPrimary
                          : Colors.white.withValues(alpha: 0.7),
                    ),
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    status,
                    maxLines: 1,
                    style: _text.copyWith(
                      fontSize: 10.sp,
                      fontWeight: FontWeight.w700,
                      color: on
                          ? const Color(0xFF2E7D32)
                          : Colors.white.withValues(alpha: 0.7),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _addonChip(
    SubscriptionPlan plan,
    String code,
    Set<String> picked,
    Color accent,
  ) {
    final a = plan.addon(code);
    if (a != null && a.isIncluded) {
      return _chip(label: addonName(code), state: _ChipState.included);
    }
    if (a == null || !a.isPaid) {
      return _chip(
        key: Key('addonNotOnPlan_${plan.planCode}_$code'),
        label: addonName(code),
        state: _ChipState.none,
      );
    }
    final on = picked.contains(code);
    return _chip(
      key: Key('auctionPlanAddon_${plan.planCode}_$code'),
      label: addonName(code),
      state: on ? _ChipState.ticked : _ChipState.offered,
      price: a.price,
      accent: accent,
      onTap: () => _toggle(plan, code),
    );
  }

  /// One module on a plan: included (green tick), sold as an add-on (tap to tick, shows its price), or not offered.
  Widget _chip({
    Key? key,
    required String label,
    required _ChipState state,
    double? price,
    VoidCallback? onTap,
    Color accent = AppColors.primary,
  }) {
    final l = context.l10n;
    final (
      Color bg,
      Color border,
      Color fg,
      IconData icon,
      String status,
    ) = switch (state) {
      _ChipState.included => (
        AppColors.white,
        AppColors.grey200,
        const Color(0xFF2E7D32),
        Icons.check_circle_rounded,
        l.addonIncluded,
      ),
      _ChipState.ticked => (
        AppColors.white,
        accent.withValues(alpha: 0.5),
        accent,
        Icons.check_box_rounded,
        '+ ${formatRupees(price ?? 0)}',
      ),
      _ChipState.offered => (
        AppColors.white,
        AppColors.grey300,
        AppColors.textPrimary,
        Icons.check_box_outline_blank_rounded,
        '+ ${formatRupees(price ?? 0)}',
      ),
      _ChipState.none => (
        AppColors.grey100,
        AppColors.grey200,
        AppColors.grey500,
        Icons.block_rounded,
        l.addonNotOnPlan,
      ),
    };
    return Material(
      key: key,
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10.r),
        side: BorderSide(color: border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(10.r),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 5.h),
          child: Row(
            children: [
              Icon(icon, size: 15.r, color: fg),
              SizedBox(width: 4.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        label,
                        maxLines: 1,
                        style: _text.copyWith(
                          fontSize: 10.sp,
                          fontWeight: FontWeight.w600,
                          color: state == _ChipState.none
                              ? AppColors.grey500
                              : AppColors.textPrimary,
                        ),
                      ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        status,
                        maxLines: 1,
                        style: _text.copyWith(
                          fontSize: 10.sp,
                          fontWeight: FontWeight.w700,
                          color: fg,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _ChipState { included, ticked, offered, none }

/// Card colours in the Vahaan Bazar theme: every plan in brand red (the icon tells the tiers apart);
/// the deposit has its own large card.
class _Tier {
  final List<Color> gradient;
  final Color accent;
  final Color tint;
  final IconData icon;
  const _Tier(this.icon)
    : gradient = const [AppColors.ctaGradientStart, AppColors.ctaGradientEnd],
      accent = AppColors.primary,
      tint = AppColors.lightOrangeBackground;

  static _Tier of(SubscriptionPlan plan) {
    final n = plan.name.toLowerCase();
    if (_isDeposit(plan)) {
      return const _Tier(Icons.account_balance_wallet_rounded);
    }
    if (n.contains('gold')) return const _Tier(Icons.workspace_premium_rounded);
    if (n.contains('silver')) return const _Tier(Icons.military_tech_rounded);
    if (n.contains('bronze')) return const _Tier(Icons.emoji_events_rounded);
    return const _Tier(Icons.local_offer_rounded);
  }
}
