import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../core/constants/app_assets.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/storage/secure_storage_service.dart';
import '../../../core/storage/storage_keys.dart';
import '../../../features/payment/controllers/payment_controller.dart';
import '../../../routes/app_routes.dart';
import '../controllers/combo_controller.dart';
import '../models/combo_listing_model.dart';
import '../services/subscription_guard_service.dart';
import '../../festive/festive_gift.dart';
import '../../festive/festive_models.dart';
import '../../festive/festive_night.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Combo icon + chip image helper — pick PNG based on combo index & plan type
// ─────────────────────────────────────────────────────────────────────────────

/// Returns the header image for a combo card by its 0-based list index.
String _comboHeaderImage(int index) {
  switch (index) {
    case 0:
      return AppAssets.subIconAllAccess; // All Access — red medal
    case 1:
      return AppAssets.subIconEssential; // Essential  — grey star
    default:
      return AppAssets.subIconCombo; // Value      — orange stack
  }
}

/// Returns the chip image for an included plan by typeCode and combo index.
String _chipImage(String typeCode, int comboIndex) {
  switch (typeCode.toUpperCase()) {
    case 'SUBT001': // Auction Access
      return comboIndex == 0
          ? AppAssets.subIconKing
          : comboIndex == 1
          ? AppAssets.subIconKing1
          : AppAssets.subIconKing2;
    case 'SUBT004': // Vehicle Details
      return comboIndex == 0
          ? AppAssets.subIconShield2
          : comboIndex == 1
          ? AppAssets.subIconShield2
          : AppAssets.subIconShield2;
    default: // Support / any other
      return comboIndex == 0
          ? AppAssets.subIconSupport
          : comboIndex == 1
          ? AppAssets.subIconSupport
          : AppAssets.subIconSupport;
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Tab 3 — Combo Plans (real API data)
// ─────────────────────────────────────────────────────────────────────────────

class ComboPlansTab extends StatelessWidget {
  const ComboPlansTab({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.isRegistered<ComboController>()
        ? Get.find<ComboController>()
        : Get.put(ComboController());

    return Obx(() {
      if (ctrl.isLoading.value) return _ComboShimmer();
      if (ctrl.errorMessage.value.isNotEmpty) {
        return FestiveNightPanel(center: true, child: _ErrorState(
          message: ctrl.errorMessage.value,
          onRetry: ctrl.retry,
        ));
      }
      final combos = ctrl.combos;
      final ownerPacks = ctrl.ownerPacks;
      if (combos.isEmpty && ownerPacks.isEmpty) {
        return FestiveNightPanel(center: true, child: _EmptyState(onRetry: ctrl.retry));
      }
      return RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () => ctrl.fetchCombos(isRefresh: true),
        child: ListView(
          padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 32.h),
          children: [
            ...combos.asMap().entries.map(
              (e) => Padding(
                padding: EdgeInsets.only(bottom: 8.h),
                child: FestiveDress(child: _ComboCard(combo: e.value, index: e.key)),
              ),
            ),
            if (ownerPacks.isNotEmpty) ...[
              if (combos.isNotEmpty) SizedBox(height: 4.h),
              Padding(
                padding: EdgeInsets.only(bottom: 10.h),
                child: FestiveNight(builder: (_, night) => Text(
                  context.l10n.profSubOwnerContactPacks,
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w600,
                    color: night ? Colors.white : AppColors.textPrimary,
                  ),
                )),
              ),
              ...ownerPacks.map(
                (p) => Padding(
                  padding: EdgeInsets.only(bottom: 12.h),
                  child: FestiveDress(child: _OwnerPackCard(pack: p)),
                ),
              ),
            ],
          ],
        ),
      );
    });
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Combo card — matches screenshot exactly
// ─────────────────────────────────────────────────────────────────────────────

class _ComboCard extends StatelessWidget {
  final ComboProduct combo;
  final int index;
  const _ComboCard({required this.combo, required this.index});

  String _fmt(double p) {
    final s = p.toStringAsFixed(0);
    if (s.length <= 3) return s;
    return '${s.substring(0, s.length - 3)},${s.substring(s.length - 3)}';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final commonDays = combo.commonValidityDays;
    // Validity badge: the one validity, or each plan's days in pill order ("30 / 15") when they differ.
    final planDays = combo.plans.take(2).map((p) => p.effectiveDays).whereType<int>().toList();
    final String? validityLabel = commonDays != null
        ? l10n.profSubValidityDays('$commonDays')
        : planDays.isNotEmpty
        ? l10n.profSubPlanDays(planDays.join(' / '))
        : null;
    // Plan pills: the two API plans, labelled with their API names (days live in the header badge).
    final pills = <Widget>[
      for (final plan in combo.plans.take(2))
        _PlanPill(
          image: _chipImage(plan.typeCode, index),
          // The plan's own name from the API (e.g. "Gold", "Pro"); the type label only if it has none.
          label: plan.name.trim().isNotEmpty ? plan.name.trim() : plan.displayName,
        ),
    ];
    // Small note on the right edge: the admin's support_label from the API, else the old support line.
    final apiLabel = combo.supportLabel ?? '';
    final supportLabel = apiLabel.isNotEmpty ? apiLabel : (index == 0
        ? l10n.profSubPrioritySupport
        : index == 1
        ? l10n.profSubStandardSupport
        : l10n.profSubEmailSupport)
        .replaceAll('\n', ' '); // the strings carry a line break for the old 3-column chips

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: AppColors.grey300),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
      Padding(
      padding: EdgeInsets.fromLTRB(12.w, 8.h, 12.w, 8.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // ── Header: icon + name + validity badge ───────────────
          Row(
            children: [
              Container(
                width: 32.r,
                height: 32.r,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF0F0),
                  borderRadius: BorderRadius.circular(9.r),
                ),
                padding: EdgeInsets.all(5.r),
                child: Image.asset(
                  _comboHeaderImage(index),
                  fit: BoxFit.contain,
                ),
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: Text(
                  combo.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontWeight: FontWeight.w600,
                    fontSize: 14.sp,
                    color: AppColors.black,
                  ),
                ),
              ),
              if (validityLabel != null) ...[
                SizedBox(width: 8.w),
                _ValidityBadge(label: validityLabel),
              ],
            ],
          ),
          SizedBox(height: 6.h),
          // ── Included plans ─────────────────────────────────────
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Wrap(spacing: 6.w, runSpacing: 6.h, children: pills),
              ),
              SizedBox(width: 6.w),
              Text(
                supportLabel,
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  fontFamily: 'Montserrat',
                  fontSize: 9.sp,
                  fontWeight: FontWeight.w500,
                  color: AppColors.grey500,
                ),
              ),
            ],
          ),
          SizedBox(height: 8.h),
          // ── Price + Pay Now ────────────────────────────────────
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    children: [
                      Text(
                        '₹${_fmt(combo.sellingPrice)}',
                        style: TextStyle(
                          fontFamily: 'Montserrat',
                          fontWeight: FontWeight.w800,
                          fontSize: 16.sp,
                          color: AppColors.primary,
                        ),
                      ),
                      if (combo.actualPrice > combo.sellingPrice) ...[
                        SizedBox(width: 6.w),
                        Text(
                          '₹${_fmt(combo.actualPrice)}',
                          style: TextStyle(
                            fontFamily: 'Montserrat',
                            fontSize: 11.sp,
                            color: AppColors.grey400,
                            decoration: TextDecoration.lineThrough,
                            decorationColor: AppColors.grey400,
                          ),
                        ),
                      ],
                      if (combo.savings > 0) ...[
                        SizedBox(width: 6.w),
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE8F5E9),
                            borderRadius: BorderRadius.circular(6.r),
                          ),
                          child: Text(
                            l10n.profSubSave(_fmt(combo.savings)),
                            style: TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: 9.sp,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF2E7D32),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              SizedBox(width: 8.w),
              _PayNowButton(
                label: l10n.profSubPayNow,
                onTap: () => _onPayNow(
                  context,
                  combo.comboCode,
                  combo.sellingPrice,
                  combo.name,
                ),
              ),
            ],
          ),
        ],
      )),
          // The festive offer's extra days for this combo; nothing when there are none.
          FestivePlanGift(
            typeCode: FestiveOffer.comboType,
            price: combo.sellingPrice,
            days: commonDays,
            isSelected: true,
            onPick: () {},
          ),
        ],
      ),
    );
  }

  void _onPayNow(
    BuildContext context,
    String comboCode,
    double price,
    String name,
  ) async {
    final userId = await SecureStorageService.to.read(StorageKeys.userId) ?? '';
    if (userId.isEmpty) {
      Get.snackbar(
        context.l10n.profSubError,
        context.l10n.pleaseLoginToContinue,
      );
      return;
    }
    final pc = Get.put(PaymentController());
    pc.onSuccess = (_, __) async {
      SubscriptionGuardService.to.invalidateAndReload();
      Get.offAllNamed(AppRoutes.mySubscriptions);
      CustomSnackbar.show(
        message: context.l10n.profSubActivatedSuccessfully(name),
        type: SnackbarType.success,
      );
    };
    pc.onFailure = (msg, __) => Get.snackbar(
      context.l10n.paymentFailed,
      msg,
      backgroundColor: Colors.red.shade100,
    );
    pc.onCancelled = () => Get.snackbar(
      context.l10n.paymentCancelled,
      context.l10n.youCancelledPayment,
      backgroundColor: Colors.orange.shade100,
    );
    await pc.initiatePayment(
      userId: userId,
      planCode: comboCode,
      forPayment: price,
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Owner Pack card
// ─────────────────────────────────────────────────────────────────────────────

class _OwnerPackCard extends StatelessWidget {
  final OwnerPackProduct pack;
  const _OwnerPackCard({required this.pack});

  String _fmt(double p) {
    final s = p.toStringAsFixed(0);
    if (s.length <= 3) return s;
    return '${s.substring(0, s.length - 3)},${s.substring(s.length - 3)}';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: const Color(0xFFEEEEEE)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      padding: EdgeInsets.all(16.r),
      child: Row(
        children: [
          Container(
            width: 52.r,
            height: 52.r,
            decoration: BoxDecoration(
              color: const Color(0xFFFFF0F0),
              borderRadius: BorderRadius.circular(14.r),
            ),
            padding: EdgeInsets.all(10.r),
            child: Image.asset(AppAssets.subIconGift, fit: BoxFit.contain),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  pack.name,
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontWeight: FontWeight.w600,
                    fontSize: 14.sp,
                    color: AppColors.black,
                  ),
                ),
                SizedBox(height: 3.h),
                Text(
                  context.l10n.profSubOwnerContactsCount(pack.contactCount),
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 11.sp,
                    color: AppColors.grey500,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: 10.w),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '₹${_fmt(pack.price)}',
                style: TextStyle(
                  fontFamily: 'Montserrat',
                  fontWeight: FontWeight.w800,
                  fontSize: 18.sp,
                  color: AppColors.primary,
                ),
              ),
              SizedBox(height: 8.h),
              _PayNowButton(
                label: context.l10n.profSubBuy,
                onTap: () =>
                    _onBuy(context, pack.planCode, pack.price, pack.name),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _onBuy(
    BuildContext context,
    String planCode,
    double price,
    String name,
  ) async {
    final userId = await SecureStorageService.to.read(StorageKeys.userId) ?? '';
    if (userId.isEmpty) {
      Get.snackbar(
        context.l10n.profSubError,
        context.l10n.pleaseLoginToContinue,
      );
      return;
    }
    final pc = Get.put(PaymentController());
    pc.onSuccess = (_, __) async {
      SubscriptionGuardService.to.invalidateAndReload();
      Get.offAllNamed(AppRoutes.mySubscriptions);
      CustomSnackbar.show(
        message: context.l10n.profSubPurchasedSuccessfully(name),
        type: SnackbarType.success,
      );
    };
    pc.onFailure = (msg, __) => Get.snackbar(
      context.l10n.paymentFailed,
      msg,
      backgroundColor: Colors.red.shade100,
    );
    pc.onCancelled = () => Get.snackbar(
      context.l10n.paymentCancelled,
      context.l10n.youCancelledPayment,
      backgroundColor: Colors.orange.shade100,
    );
    await pc.initiatePayment(
      userId: userId,
      planCode: planCode,
      forPayment: price,
    );
  }
}

/// Compact included-plan pill: small icon + one-line label.
class _PlanPill extends StatelessWidget {
  final String image;
  final String label;
  const _PlanPill({required this.image, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 7.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F7F7),
        borderRadius: BorderRadius.circular(8.r),
        border: Border.all(color: AppColors.grey200),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(image, width: 14.r, height: 14.r, fit: BoxFit.contain),
          SizedBox(width: 4.w),
          Text(
            label,
            maxLines: 1,
            softWrap: false,
            style: TextStyle(
              fontFamily: 'Montserrat',
              fontSize: 10.sp,
              fontWeight: FontWeight.w500,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

/// "365 days validity" — the admin-set combo validity (or the plans' shared days).
class _ValidityBadge extends StatelessWidget {
  final String label;
  const _ValidityBadge({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 7.w, vertical: 3.h),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(20.r),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.schedule_rounded, size: 11.r, color: AppColors.primary),
          SizedBox(width: 3.w),
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Montserrat',
              fontSize: 9.5.sp,
              fontWeight: FontWeight.w700,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _PayNowButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _PayNowButton({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GradientButton.filled(
      text: label,
      onPressed: onTap,
      width: 100.w,
      height: 28.h,
      fontSize: 12.sp,
      fontWeight: FontWeight.w600,
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Shimmer skeleton
// ─────────────────────────────────────────────────────────────────────────────

/// Mirrors the loaded screen: four compact combo cards (header with validity
/// badge, plan pills, price row with the Pay Now button).
class _ComboShimmer extends StatelessWidget {
  BoxDecoration _cardDecoration(Color border) => BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(16.r),
    border: Border.all(color: border),
    boxShadow: [
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.06),
        blurRadius: 12,
        offset: const Offset(0, 3),
      ),
    ],
  );

  Widget _comboCard() => Container(
    decoration: _cardDecoration(AppColors.grey300),
    padding: EdgeInsets.fromLTRB(12.w, 10.h, 12.w, 10.h),
    child: AppShimmer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SkeletonBox(width: 32.r, height: 32.r, radius: 9),
              SizedBox(width: 10.w),
              SkeletonBox(width: 140.w, height: 14.h),
              const Spacer(),
              SkeletonBox(width: 80.w, height: 16.h, radius: 20),
            ],
          ),
          SizedBox(height: 8.h),
          Row(
            children: [
              SkeletonBox(width: 96.w, height: 22.h, radius: 8),
              SizedBox(width: 6.w),
              SkeletonBox(width: 96.w, height: 22.h, radius: 8),
              SizedBox(width: 6.w),
              SkeletonBox(width: 80.w, height: 22.h, radius: 8),
            ],
          ),
          SizedBox(height: 10.h),
          Row(
            children: [
              SkeletonBox(width: 64.w, height: 18.h),
              SizedBox(width: 6.w),
              SkeletonBox(width: 40.w, height: 11.h),
              const Spacer(),
              SkeletonBox(width: 100.w, height: 28.h, radius: 20),
            ],
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => ListView(
    padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 32.h),
    physics: const NeverScrollableScrollPhysics(),
    children: [
      for (var i = 0; i < 4; i++) ...[
        _comboCard(),
        SizedBox(height: 10.h),
      ],
    ],
  );
}

// ─────────────────────────────────────────────────────────────────────────────
// Empty + Error states
// ─────────────────────────────────────────────────────────────────────────────

class _EmptyState extends StatelessWidget {
  final VoidCallback onRetry;
  const _EmptyState({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(32.w),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(AppAssets.subIconCombo, width: 64.r, height: 64.r),
            SizedBox(height: 16.h),
            Text(
              context.l10n.profSubNoComboPlans,
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontWeight: FontWeight.w600,
                fontSize: 16.sp,
                color: AppColors.textPrimary,
              ),
            ),
            SizedBox(height: 8.h),
            Text(
              context.l10n.profSubNoComboPlansAvailable,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 13.sp,
                color: AppColors.grey500,
              ),
            ),
            SizedBox(height: 20.h),
            GestureDetector(
              onTap: onRetry,
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 12.h),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(8.r),
                ),
                child: Text(
                  context.l10n.retry,
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontWeight: FontWeight.w600,
                    fontSize: 13.sp,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _ErrorState({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(32.w),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.wifi_off_rounded, size: 48.r, color: AppColors.grey300),
            SizedBox(height: 16.h),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 13.sp,
                color: AppColors.grey500,
                height: 1.5,
              ),
            ),
            SizedBox(height: 16.h),
            GestureDetector(
              onTap: onRetry,
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 12.h),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(8.r),
                ),
                child: Text(
                  context.l10n.retry,
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontWeight: FontWeight.w600,
                    fontSize: 13.sp,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
