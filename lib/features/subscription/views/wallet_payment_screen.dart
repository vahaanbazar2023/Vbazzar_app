import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/constants/app_assets.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/legal_links.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/design_system/loaders/app_shimmer.dart';
import '../../../core/design_system/templates/app_layout.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../features/subscription/controllers/subscription_confirm_controller.dart';
import '../models/subscription_plan.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Wallet Payment Screen — uses AppLayout + SubscriptionConfirmController
// ─────────────────────────────────────────────────────────────────────────────
class WalletPaymentScreen extends StatelessWidget {
  final SubscriptionPlan plan;
  final String source;

  /// Extra args (e.g. pending_vehicle_id) carried from the originating screen.
  final Map<String, dynamic> extraArgs;

  const WalletPaymentScreen({
    super.key,
    required this.plan,
    required this.source,
    this.extraArgs = const {},
  });

  @override
  Widget build(BuildContext context) {
    final controller = Get.put(
      SubscriptionConfirmController(
        planArg: plan,
        sourceArg: source,
        extraArgs: extraArgs,
      ),
      tag: 'wallet_$source',
    );

    return AppLayout(
      title: context.l10n.myWallet,
      subtitle: '',
      showBack: true,
      onBack: () => Get.back(),
      body: _WalletBody(controller: controller, plan: plan),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Body content
// ─────────────────────────────────────────────────────────────────────────────
class _WalletBody extends StatefulWidget {
  final SubscriptionConfirmController controller;
  final SubscriptionPlan plan;

  const _WalletBody({required this.controller, required this.plan});

  @override
  State<_WalletBody> createState() => _WalletBodyState();
}

class _TermsBullet extends StatelessWidget {
  final String text;
  final Color color;

  const _TermsBullet({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          margin: const EdgeInsets.only(top: 6),
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontWeight: FontWeight.w400,
              fontSize: 12.5,
              color: color,
              letterSpacing: 0.25,
              height: 1.45,
            ),
          ),
        ),
      ],
    );
  }
}

/// Loading placeholder for the wallet payment body — same balance bar, plan
/// card, checkbox row, outlined proceed button and terms box as the real
/// layout, with shimmering blocks where their content goes.
class _WalletSkeleton extends StatelessWidget {
  const _WalletSkeleton();

  static const _ctaStart = Color(0xFFBB2625);

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Balance bar
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
          child: Container(
            height: 46,
            decoration: BoxDecoration(
              color: const Color(0xFFECEAE9),
              borderRadius: BorderRadius.circular(AppSizes.radiusMd),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: AppShimmer(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: const [
                  SkeletonBox(width: 190, height: 14),
                  SkeletonBox(width: 60, height: 20),
                ],
              ),
            ),
          ),
        ),
        // Plan card
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFFFFF2F2),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(width: 1.5, color: _ctaStart),
              boxShadow: [
                BoxShadow(
                  color: _ctaStart.withValues(alpha: 0.34),
                  offset: const Offset(2, 4),
                  blurRadius: 11.4,
                ),
              ],
            ),
            padding: const EdgeInsets.all(16),
            child: AppShimmer(
              child: Row(
                children: const [
                  SkeletonBox(width: 37, height: 36, radius: 18),
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SkeletonBox(width: 90, height: 22),
                        SizedBox(height: 8),
                        SkeletonBox(width: 140, height: 18),
                      ],
                    ),
                  ),
                  SkeletonBox(width: 70, height: 22),
                ],
              ),
            ),
          ),
        ),
        // Pay-from-wallet checkbox row
        Padding(
          padding: const EdgeInsets.fromLTRB(21, 24, 16, 0),
          child: AppShimmer(
            child: Row(
              children: const [
                SkeletonBox(width: 18, height: 18, radius: 5),
                SizedBox(width: 10),
                SkeletonBox(width: 200, height: 14),
              ],
            ),
          ),
        ),
        // Proceed button (outlined)
        Padding(
          padding: const EdgeInsets.fromLTRB(45, 24, 45, 0),
          child: Container(
            height: 56,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(188),
              border: Border.all(width: 1, color: AppColors.grey300),
            ),
            child: const Center(
              child: AppShimmer(child: SkeletonBox(width: 170, height: 16)),
            ),
          ),
        ),
        // Terms box
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFFDF5F5),
                borderRadius: BorderRadius.circular(AppSizes.radiusMd),
                border: Border.all(
                  color: const Color(0xFFA40301).withValues(alpha: 0.15),
                  width: 1,
                ),
              ),
              child: AppShimmer(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SkeletonBox(width: 140, height: 14),
                    const SizedBox(height: 14),
                    for (var i = 0; i < 3; i++) ...[
                      const SkeletonBox(height: 11),
                      const SizedBox(height: 5),
                      const SkeletonBox(width: 180, height: 11),
                      const SizedBox(height: 12),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _WalletBodyState extends State<_WalletBody> {
  bool _payFromWallet = false;

  // Gradient colors from Figma (CTA gradient)
  static const _ctaStart = Color(0xFFBB2625);
  static const _ctaEnd = Color(0xFF67100B);

  // Card background
  static const _cardBg = Color(0xFFFFF2F2);

  // Balance bar background
  static const _balanceBg = Color(0xFFECEAE9);

  // Terms text color
  static const _termsColor = Color(0xFFA40301);

  String? get _tierAsset {
    switch (widget.plan.name.toLowerCase()) {
      case 'gold':
        return AppAssets.tierGold;
      case 'silver':
        return AppAssets.tierSilver;
      case 'bronze':
        return AppAssets.tierBronze;
      default:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (widget.controller.isLoading.value) {
        return const _WalletSkeleton();
      }

      final eligibility = widget.controller.eligibility.value;
      final walletBalance = eligibility?.walletBalance ?? 0;
      final hasWalletBalance = walletBalance > 0;
      final hasRedeemable = eligibility?.hasRedeemableAmount ?? false;

      return Column(
        children: [
          // ── Available Wallet Balance ──
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
            child: Container(
              decoration: BoxDecoration(
                color: _balanceBg,
                borderRadius: BorderRadius.circular(AppSizes.radiusMd),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      context.l10n.profSubAvailableWalletBalance,
                      style: const TextStyle(
                        fontFamily: 'Plus Jakarta Sans',
                        fontWeight: FontWeight.w500,
                        fontSize: 16,
                        color: Color(0xB8000000),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '₹${walletBalance.toStringAsFixed(walletBalance % 1 == 0 ? 0 : 2)}',
                    style: const TextStyle(
                      fontFamily: 'Plus Jakarta Sans',
                      fontWeight: FontWeight.w600,
                      fontSize: 20,
                      color: Colors.black,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ── Subscription Plan Card ──
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Container(
              decoration: BoxDecoration(
                color: _cardBg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(width: 1.5, color: _ctaStart),
                boxShadow: [
                  BoxShadow(
                    color: _ctaStart.withOpacity(0.34),
                    offset: const Offset(2, 4),
                    blurRadius: 11.4,
                  ),
                ],
              ),
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  // Tier icon
                  SizedBox(
                    width: 37,
                    height: 36,
                    child: _tierAsset != null
                        ? Image.asset(_tierAsset!, fit: BoxFit.contain)
                        : Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColors.primaryLight.withOpacity(0.12),
                              border: Border.all(
                                color: AppColors.primaryLight,
                                width: 1.8,
                              ),
                            ),
                            child: Center(
                              child: Text(
                                widget.plan.name[0].toUpperCase(),
                                style: const TextStyle(
                                  fontFamily: 'Montserrat',
                                  fontWeight: FontWeight.w600,
                                  fontSize: 18,
                                  color: AppColors.primaryLight,
                                ),
                              ),
                            ),
                          ),
                  ),
                  const SizedBox(width: 12),

                  // Name + validity
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.plan.name,
                          style: const TextStyle(
                            fontFamily: 'Plus Jakarta Sans',
                            fontWeight: FontWeight.w600,
                            fontSize: 23,
                            color: Colors.black,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          context.l10n.validity(widget.plan.metricLabel),
                          style: const TextStyle(
                            fontFamily: 'Montserrat',
                            fontWeight: FontWeight.w500,
                            fontSize: 19,
                            color: Colors.black,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Price — show strikethrough original + final when wallet is used
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      if (_payFromWallet &&
                          widget.controller.isPriceDiscounted.value)
                        Text(
                          '₹${widget.plan.price.toStringAsFixed(widget.plan.price % 1 == 0 ? 0 : 2)}',
                          style: const TextStyle(
                            fontFamily: 'Plus Jakarta Sans',
                            fontWeight: FontWeight.w500,
                            fontSize: 16,
                            color: AppColors.grey400,
                            decoration: TextDecoration.lineThrough,
                            decorationColor: AppColors.grey400,
                          ),
                        ),
                      if (_payFromWallet &&
                          widget.controller.isPriceDiscounted.value)
                        const SizedBox(height: 2),
                      Text(
                        _payFromWallet &&
                                widget.controller.isPriceDiscounted.value
                            ? widget.controller.priceDisplay.value
                            : '₹${widget.plan.price.toStringAsFixed(widget.plan.price % 1 == 0 ? 0 : 2)}',
                        style: TextStyle(
                          fontFamily: 'Plus Jakarta Sans',
                          fontWeight: FontWeight.w600,
                          fontSize:
                              _payFromWallet &&
                                  widget.controller.isPriceDiscounted.value
                              ? 20
                              : 22,
                          color:
                              _payFromWallet &&
                                  widget.controller.isPriceDiscounted.value
                              ? _ctaStart
                              : Colors.black,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // ── Pay from wallet balance checkbox ──
          Padding(
            padding: const EdgeInsets.fromLTRB(21, 24, 16, 0),
            child: GestureDetector(
              onTap: hasWalletBalance && hasRedeemable
                  ? () {
                      setState(() => _payFromWallet = !_payFromWallet);
                      widget.controller.toggleWallet(_payFromWallet);
                    }
                  : null,
              child: Row(
                children: [
                  // Gradient border checkbox
                  Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(
                        width: 1.1,
                        color: hasWalletBalance && hasRedeemable
                            ? _ctaStart
                            : AppColors.grey400,
                      ),
                    ),
                    child: _payFromWallet
                        ? Container(
                            margin: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(2),
                              gradient: const LinearGradient(
                                colors: [_ctaStart, _ctaEnd],
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                              ),
                            ),
                          )
                        : null,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      context.l10n.profSubPayFromWalletBalance,
                      style: TextStyle(
                        fontFamily: 'Montserrat',
                        fontWeight: FontWeight.w500,
                        fontSize: 16,
                        color: hasWalletBalance && hasRedeemable
                            ? Colors.black
                            : AppColors.grey400,
                        letterSpacing: 0.32,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ── Proceed Payment Button ──
          Padding(
            padding: const EdgeInsets.fromLTRB(45, 24, 45, 0),
            child: GestureDetector(
              onTap: widget.controller.isPaymentInProgress.value
                  ? null
                  : widget.controller.onProceedPayment,
              child: Container(
                height: 56,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(188),
                  border: Border.all(width: 1, color: _ctaStart),
                  color: Colors.transparent,
                ),
                child: Center(
                  child: widget.controller.isPaymentInProgress.value
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: _ctaStart,
                          ),
                        )
                      : ShaderMask(
                          shaderCallback: (bounds) => const LinearGradient(
                            colors: [_ctaStart, _ctaEnd],
                          ).createShader(bounds),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              context.l10n.profSubProceedPaymentAmount(
                                widget.controller.priceDisplay.value,
                              ),
                              maxLines: 1,
                              style: const TextStyle(
                                fontFamily: 'Montserrat',
                                fontWeight: FontWeight.w600,
                                fontSize: 18,
                                color: Colors.white,
                                letterSpacing: 0.36,
                              ),
                            ),
                          ),
                        ),
                ),
              ),
            ),
          ),

          // ── Terms & Conditions ──
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFFDF5F5),
                  borderRadius: BorderRadius.circular(AppSizes.radiusMd),
                  border: Border.all(
                    color: _termsColor.withOpacity(0.15),
                    width: 1,
                  ),
                ),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header
                      Row(
                        children: [
                          Container(
                            width: 4,
                            height: 16,
                            decoration: BoxDecoration(
                              color: _termsColor,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              context.l10n.profSubTermsConditions,
                              style: const TextStyle(
                                fontFamily: 'Montserrat',
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                                color: _termsColor,
                                letterSpacing: 0.2,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // Bullet points
                      _TermsBullet(
                        text: context.l10n.profSubWalletTerm1,
                        color: AppColors.grey650,
                      ),
                      const SizedBox(height: 10),
                      _TermsBullet(
                        text: context.l10n.profSubWalletTerm2,
                        color: AppColors.grey650,
                      ),
                      const SizedBox(height: 10),
                      _TermsBullet(
                        text: context.l10n.profSubWalletTerm3,
                        color: AppColors.grey650,
                      ),
                      const SizedBox(height: 12),
                      const TermsAndConditionsLink(fontSize: 13),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    });
  }
}
