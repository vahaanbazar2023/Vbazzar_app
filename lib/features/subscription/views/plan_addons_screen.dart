import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/design_system/templates/app_layout.dart';
import '../../../core/extensions/context_extensions.dart';
import '../models/plan_addon.dart';
import '../services/plan_addon_gate.dart';
import 'auction_plans_screen.dart' show auctionAddonCodes;

// For a user who already has an auction plan (e.g. Gold, 365 days) and taps a locked module: the plan at the top
// with its end date, and every add-on the plan sells, ticked by default. Add-ons run until the plan ends, so the
// validity shown on each is the plan's. One payment for the ticked ones. Replaces the small "locked" popup.

/// What the user chose on the screen.
sealed class PlanAddonsChoice {
  const PlanAddonsChoice();
}

/// Pay for these add-ons on the plan.
class PayPlanAddons extends PlanAddonsChoice {
  final List<String> addonCodes;
  const PayPlanAddons(this.addonCodes);
}

/// Look at other plans instead (the plan doesn't sell the module).
class SeeOtherPlans extends PlanAddonsChoice {
  const SeeOtherPlans();
}

class PlanAddonsScreen extends StatefulWidget {
  /// The user's running plan.
  final RunningAuctionPlan plan;

  /// The module tapped: shown first and ticked.
  final String focus;

  const PlanAddonsScreen({super.key, required this.plan, required this.focus});

  @override
  State<PlanAddonsScreen> createState() => _PlanAddonsScreenState();
}

class _PlanAddonsScreenState extends State<PlanAddonsScreen> {
  late final Set<String> _picked;

  RunningAuctionPlan get _plan => widget.plan;

  /// The tapped module first, then the other.
  List<String> get _codes => [
    widget.focus,
    ...auctionAddonCodes.where((c) => c != widget.focus),
  ];

  @override
  void initState() {
    super.initState();
    // Every add-on the plan sells, ticked; the user can untick.
    _picked = {
      for (final c in _codes)
        if (_plan.addon(c)?.canBuy ?? false) c,
    };
  }

  double get _total =>
      _picked.fold<double>(0, (s, c) => s + (_plan.addon(c)?.price ?? 0));

  TextStyle get _text =>
      TextStyle(fontFamily: 'Montserrat', color: AppColors.textPrimary);

  String? get _until => _plan.endDate == null
      ? null
      : DateFormat('d MMM yyyy').format(_plan.endDate!.toLocal());

  int? get _daysLeft {
    final end = _plan.endDate;
    if (end == null) return null;
    final today = DateUtils.dateOnly(DateTime.now());
    final d = DateUtils.dateOnly(end.toLocal()).difference(today).inDays;
    return d < 0 ? 0 : d;
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final sellsFocus = _plan.addon(widget.focus)?.canBuy ?? false;
    final focusPending = _plan.addon(widget.focus)?.isPending ?? false;
    return AppLayout(
      title: l.addonPageTitle,
      showBack: true,
      showBottomNav: false,
      bodyColor: AppColors.grey100,
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 16.h),
              children: [
                _planCard(),
                SizedBox(height: 18.h),
                Text(
                  l.addonPageChoose,
                  style: _text.copyWith(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  _until == null
                      ? l.addonEndsWithPlan
                      : l.addonPageEndsOn(_until!),
                  style: _text.copyWith(
                    fontSize: 11.5.sp,
                    color: AppColors.grey600,
                  ),
                ),
                SizedBox(height: 12.h),
                for (final c in _codes) ...[
                  _addonCard(c),
                  SizedBox(height: 10.h),
                ],
                if (!sellsFocus && !focusPending) ...[
                  SizedBox(height: 4.h),
                  Text(
                    l.addonLockedPickPlan(addonName(widget.focus)),
                    textAlign: TextAlign.center,
                    style: _text.copyWith(
                      fontSize: 12.sp,
                      color: AppColors.grey600,
                    ),
                  ),
                ],
                Center(
                  child: TextButton(
                    key: const Key('planAddonsSeePlans'),
                    onPressed: () => Get.back(result: const SeeOtherPlans()),
                    child: Text(
                      l.addonSeePlans,
                      style: _text.copyWith(
                        fontSize: 13.sp,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          _payBar(),
        ],
      ),
    );
  }

  /// The running plan: name, valid till, days left, and what it already opens.
  Widget _planCard() {
    final l = context.l10n;
    final days = _daysLeft;
    final open = [
      l.aucLiveBidding,
      for (final c in auctionAddonCodes)
        if (_plan.addon(c)?.isOpen ?? false) addonName(c),
    ];
    return Container(
      key: const Key('planAddonsPlanCard'),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16.r),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.ctaGradientStart, AppColors.ctaGradientEnd],
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.25),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -36.r,
            top: -46.r,
            child: Container(
              width: 140.r,
              height: 140.r,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.white.withValues(alpha: 0.08),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.all(16.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44.r,
                      height: 44.r,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.white.withValues(alpha: 0.16),
                        border: Border.all(
                          color: AppColors.white.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Icon(
                        Icons.workspace_premium_rounded,
                        color: const Color(0xFFFFD976),
                        size: 24.r,
                      ),
                    ),
                    SizedBox(width: 12.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l.addonPageYourPlan,
                            style: _text.copyWith(
                              fontSize: 10.5.sp,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.6,
                              color: AppColors.white.withValues(alpha: 0.8),
                            ),
                          ),
                          Text(
                            _plan.planName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _text.copyWith(
                              fontSize: 18.sp,
                              fontWeight: FontWeight.w800,
                              color: AppColors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (_until != null) ...[
                  SizedBox(height: 12.h),
                  Row(
                    children: [
                      Icon(
                        Icons.event_available_rounded,
                        size: 16.r,
                        color: const Color(0xFFFFD976),
                      ),
                      SizedBox(width: 6.w),
                      Expanded(
                        child: Text(
                          days == null
                              ? l.addonPageValidTill(_until!)
                              : '${l.addonPageValidTill(_until!)} · ${l.addonPageDaysLeft(days)}',
                          key: const Key('planAddonsValidity'),
                          style: _text.copyWith(
                            fontSize: 12.5.sp,
                            fontWeight: FontWeight.w600,
                            color: AppColors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                SizedBox(height: 12.h),
                Wrap(
                  spacing: 6.w,
                  runSpacing: 6.h,
                  children: [
                    for (final name in open)
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 10.w,
                          vertical: 5.h,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.black.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(20.r),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.check_circle_rounded,
                              size: 13.r,
                              color: const Color(0xFFFFD976),
                            ),
                            SizedBox(width: 4.w),
                            Text(
                              name,
                              style: _text.copyWith(
                                fontSize: 11.sp,
                                fontWeight: FontWeight.w600,
                                color: AppColors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// One add-on: tick to buy (price, runs till the plan ends), or why it can't be bought here.
  Widget _addonCard(String code) {
    final l = context.l10n;
    final a = _plan.addon(code);
    final canBuy = a?.canBuy ?? false;
    final on = _picked.contains(code);
    final icon = code == PlanAddonCode.approvedVehicles
        ? Icons.verified_rounded
        : Icons.car_crash_rounded;
    final subtitle = code == PlanAddonCode.approvedVehicles
        ? l.approvedVehiclesSubtitle
        : l.salvageAuctionSubtitle;
    final (String status, Color statusColor) = switch (a?.state) {
      'included' => (l.addonIncluded, AppColors.successDark),
      'active' || 'covered' => (l.addonPageAlreadyOpen, AppColors.successDark),
      'pending' => (l.addonPagePending, AppColors.grey700),
      'available' when canBuy => (
        _until == null ? l.addonEndsWithPlan : l.addonPageRunsTill(_until!),
        AppColors.grey600,
      ),
      _ => (l.addonNotOnPlan, AppColors.grey500),
    };
    final card = Material(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(14.r),
      child: InkWell(
        key: Key('planAddon_$code'),
        borderRadius: BorderRadius.circular(14.r),
        onTap: canBuy
            ? () =>
                  setState(() => on ? _picked.remove(code) : _picked.add(code))
            : null,
        child: Container(
          padding: EdgeInsets.all(14.w),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14.r),
            border: Border.all(
              color: on ? AppColors.primary : AppColors.grey200,
              width: on ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 42.r,
                height: 42.r,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: canBuy
                      ? AppColors.lightOrangeBackground
                      : AppColors.grey100,
                ),
                child: Icon(
                  icon,
                  size: 22.r,
                  color: canBuy ? AppColors.primary : AppColors.grey500,
                ),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      addonName(code),
                      style: _text.copyWith(
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: 2.h),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: _text.copyWith(
                        fontSize: 11.sp,
                        color: AppColors.grey600,
                      ),
                    ),
                    SizedBox(height: 6.h),
                    Text(
                      status,
                      key: Key('planAddonStatus_$code'),
                      style: _text.copyWith(
                        fontSize: 11.sp,
                        fontWeight: FontWeight.w600,
                        color: statusColor,
                      ),
                    ),
                  ],
                ),
              ),
              if (canBuy) ...[
                SizedBox(width: 8.w),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      formatRupees(a!.price ?? 0),
                      key: Key('planAddonPrice_$code'),
                      style: _text.copyWith(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary,
                      ),
                    ),
                    SizedBox(height: 6.h),
                    Icon(
                      on
                          ? Icons.check_box_rounded
                          : Icons.check_box_outline_blank_rounded,
                      size: 24.r,
                      color: on ? AppColors.primary : AppColors.grey400,
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
    return _withPickedBadge(selected: on, child: card);
  }

  /// The same corner tick the plans page uses for the picked card.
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
                key: const Key('planAddonPickedBadge'),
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

  /// Pinned: how many add-ons, the total, and a compact pay button like the plans page.
  Widget _payBar() {
    final l = context.l10n;
    final count = _picked.length;
    return Container(
      padding: EdgeInsets.fromLTRB(
        16.w,
        10.h,
        16.w,
        10.h + MediaQuery.paddingOf(context).bottom,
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
      child: Row(
        key: const Key('planAddonsPay'),
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  count == 0 ? l.addonPageNonePicked : l.addonPagePicked(count),
                  style: _text.copyWith(
                    fontSize: 11.sp,
                    color: AppColors.grey600,
                  ),
                ),
                Text(
                  formatRupees(_total),
                  key: const Key('planAddonsTotal'),
                  style: _text.copyWith(
                    fontSize: 18.sp,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
          ),
          Opacity(
            opacity: count == 0 ? 0.45 : 1,
            child: KeyedSubtree(
              key: const Key('planAddonsPayButton'),
              child: GradientButton.filled(
                text: l.profSubPayNow,
                onPressed: count == 0
                    ? null
                    : () => Get.back(
                        result: PayPlanAddons(
                          // In screen order, so the tapped module comes first.
                          [
                            for (final c in _codes)
                              if (_picked.contains(c)) c,
                          ],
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
    );
  }
}
