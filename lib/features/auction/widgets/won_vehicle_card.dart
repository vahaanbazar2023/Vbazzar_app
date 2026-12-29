import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/design_system/tokens/app_radius.dart';
import '../../../core/design_system/tokens/app_spacing.dart';
import '../../../core/extensions/context_extensions.dart';

/// A won vehicle in My Wins, for live and salvage auctions.
class WonVehicleCard extends StatelessWidget {
  final List<String> images;
  final String title;
  final String paymentStatus;
  final bool isPaid;
  final bool letterSent;
  final int winningBid;
  final VoidCallback onViewDetails;

  /// Under "View details" (winning letter download).
  final Widget? extraAction;

  const WonVehicleCard({
    super.key,
    required this.images,
    required this.title,
    required this.paymentStatus,
    required this.isPaid,
    required this.letterSent,
    required this.winningBid,
    required this.onViewDetails,
    this.extraAction,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: AppRadius.borderRadiusMd,
        border: Border.all(color: AppColors.grey200),
        boxShadow: [
          BoxShadow(
            color: const Color(0x0A000000),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Image carousel ────────────────────────────────────────────────
          Stack(
            children: [
              NetworkImageCarousel(imageUrls: images, height: 200.h),
              // Win badge
              Positioned(
                top: 10,
                left: 10,
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: 10.w,
                    vertical: 4.h,
                  ),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [
                        AppColors.ctaGradientStart,
                        AppColors.ctaGradientEnd,
                      ],
                    ),
                    borderRadius: BorderRadius.circular(20.r),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.emoji_events_rounded,
                        color: Colors.white,
                        size: 11.r,
                      ),
                      SizedBox(width: 4.w),
                      Flexible(
                        child: Text(
                          context.l10n.wonBadge,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Montserrat',
                            fontSize: 9.sp,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            letterSpacing: 1,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          // ── Content ───────────────────────────────────────────────────────
          Container(
            color: AppColors.lightOrangeBackground.withValues(alpha: 0.5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Title
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.sm,
                    AppSpacing.md,
                    0,
                  ),
                  child: Text(
                    title,
                    style: TextStyle(
                      fontFamily: 'Montserrat',
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w600,
                      color: AppColors.black,
                    ),
                  ),
                ),

                // Bid/payment info
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.sm,
                    AppSpacing.md,
                    0,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: AppSpacing.lg,
                        runSpacing: AppSpacing.xs,
                        children: [
                          _InfoChip(
                            label: context.l10n.paymentChip,
                            value: paymentStatus,
                            color: isPaid
                                ? AppColors.success
                                : AppColors.warning,
                          ),
                          _InfoChip(
                            label: context.l10n.letterChip,
                            value: letterSent
                                ? context.l10n.sentStatus
                                : context.l10n.pendingStatus,
                            color: letterSent
                                ? AppColors.success
                                : AppColors.grey600,
                          ),
                        ],
                      ),
                      SizedBox(height: AppSpacing.xs),
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              context.l10n.winningBidLabel,
                              style: TextStyle(
                                fontFamily: 'Montserrat',
                                fontSize: 14.sp,
                                color: AppColors.lightOrangeDark,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          SizedBox(width: AppSpacing.sm),
                          GradientText(
                            '₹ ${_fmt(winningBid)}',
                            style: TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: 16.sp,
                              fontWeight: FontWeight.w600,
                              color: AppColors.black,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                SizedBox(height: AppSpacing.sm),

                // Buttons
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    0,
                    AppSpacing.md,
                    AppSpacing.md,
                  ),
                  child: Column(
                    children: [
                      GradientButton.filled(
                        text: context.l10n.viewDetails,
                        width: double.infinity,
                        onPressed: onViewDetails,
                      ),
                      if (extraAction != null) ...[
                        SizedBox(height: AppSpacing.sm),
                        extraAction!,
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _fmt(int n) {
    if (n == 0) return '0';
    final s = n.toString();
    final buf = StringBuffer();
    int c = 0;
    for (int i = s.length - 1; i >= 0; i--) {
      if (c > 0 && c % 3 == 0) buf.write(',');
      buf.write(s[i]);
      c++;
    }
    return buf.toString().split('').reversed.join();
  }
}

class _InfoChip extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _InfoChip({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            '$label : ',
            style: TextStyle(
              fontFamily: 'Montserrat',
              fontSize: 13.sp,
              color: AppColors.lightOrangeDark,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Flexible(
          child: Text(
            value,
            style: TextStyle(
              fontFamily: 'Montserrat',
              fontSize: 13.sp,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}

/// Loading skeleton: mirrors [WonVehicleCard].
class WonVehicleCardSkeletonList extends StatelessWidget {
  const WonVehicleCardSkeletonList({super.key});

  @override
  Widget build(BuildContext context) {
    return SkeletonList(
      count: 3,
      spacing: AppSpacing.md,
      padding: EdgeInsets.all(AppSpacing.md),
      itemBuilder: (_, __) => const _WinCardSkeleton(),
    );
  }
}

class _WinCardSkeleton extends StatelessWidget {
  const _WinCardSkeleton();

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: AppRadius.borderRadiusMd,
        border: Border.all(color: AppColors.grey200),
        boxShadow: [
          BoxShadow(
            color: const Color(0x0A000000),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppShimmer(
            child: SkeletonBox(
              width: double.infinity,
              height: 200.h,
              radius: 0,
            ),
          ),
          Container(
            color: AppColors.lightOrangeBackground.withValues(alpha: 0.5),
            padding: EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              AppSpacing.md,
            ),
            child: AppShimmer(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBox(width: 230.w, height: 16.h),
                  SizedBox(height: AppSpacing.sm),
                  Row(
                    children: [
                      SkeletonBox(width: 120.w, height: 14.h),
                      SizedBox(width: AppSpacing.lg),
                      SkeletonBox(width: 110.w, height: 14.h),
                    ],
                  ),
                  SizedBox(height: AppSpacing.xs),
                  Row(
                    children: [
                      SkeletonBox(width: 100.w, height: 15.h),
                      SizedBox(width: AppSpacing.sm),
                      SkeletonBox(width: 90.w, height: 18.h),
                    ],
                  ),
                  SizedBox(height: AppSpacing.sm),
                  SkeletonBox(height: 48.h, radius: 188),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
