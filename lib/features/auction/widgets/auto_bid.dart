import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/extensions/context_extensions.dart';

// Auto-bid switch and dialog parts, shared by live and salvage auctions.

/// Auto-bid switch with its status, and "edit limit" when [onEditLimit] is given.
class AutoBidSwitchRow extends StatelessWidget {
  final bool on;
  final String status;
  final bool busy;
  final ValueChanged<bool> onChanged;
  final VoidCallback? onEditLimit;
  const AutoBidSwitchRow({
    super.key,
    required this.on,
    required this.status,
    required this.busy,
    required this.onChanged,
    this.onEditLimit,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.fromLTRB(12.w, 0, 12.w, 10.h),
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
      decoration: BoxDecoration(
        color: on
            ? AppColors.primary.withValues(alpha: 0.08)
            : const Color(0xFFF7F7F7),
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(
          color: on
              ? AppColors.primary.withValues(alpha: 0.35)
              : AppColors.grey200,
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.bolt_rounded,
            size: 20.r,
            color: on ? AppColors.primary : AppColors.grey500,
          ),
          SizedBox(width: 8.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.l10n.aucAutoBid,
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                SizedBox(height: 2.h),
                Text(
                  status,
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 10.sp,
                    color: AppColors.textSecondary,
                  ),
                ),
                if (on && onEditLimit != null)
                  InkWell(
                    onTap: busy ? null : onEditLimit,
                    child: Padding(
                      padding: EdgeInsets.only(top: 4.h, bottom: 2.h),
                      child: Text(
                        context.l10n.aucAutoBidEditLimit,
                        style: TextStyle(
                          fontFamily: 'Montserrat',
                          fontSize: 11.sp,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                          decoration: TextDecoration.underline,
                          decorationColor: AppColors.primary,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Semantics(
            label: context.l10n.aucAutoBid,
            child: Switch.adaptive(
              value: on,
              activeTrackColor: AppColors.primary,
              onChanged: busy ? null : onChanged,
            ),
          ),
        ],
      ),
    );
  }
}

/// Brand-red gradient header of the auto-bid dialogs: auto-bid badge, title and
/// the vehicle it applies to, with a large faded gavel as a watermark.
class AutoBidDialogHeader extends StatelessWidget {
  final String title;
  final String vehicleTitle;
  final String registrationNo;
  final bool editing;
  const AutoBidDialogHeader({
    super.key,
    required this.title,
    required this.vehicleTitle,
    required this.registrationNo,
    required this.editing,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.ctaGradientStart, AppColors.ctaGradientEnd],
        ),
      ),
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          Positioned(
            right: -18.w,
            bottom: -22.h,
            child: ExcludeSemantics(
              child: Icon(
                Icons.gavel_rounded,
                size: 118.r,
                color: Colors.white.withValues(alpha: 0.10),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(20.w, 20.h, 20.w, 18.h),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 46.r,
                  height: 46.r,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Icon(
                    editing ? Icons.tune_rounded : Icons.bolt_rounded,
                    color: Colors.white,
                    size: 26.r,
                  ),
                ),
                SizedBox(width: 14.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontFamily: 'Montserrat',
                          fontSize: 17.sp,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          height: 1.25,
                        ),
                      ),
                      if (vehicleTitle.isNotEmpty) ...[
                        SizedBox(height: 4.h),
                        Text(
                          vehicleTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Montserrat',
                            fontSize: 12.5.sp,
                            fontWeight: FontWeight.w600,
                            color: Colors.white.withValues(alpha: 0.88),
                          ),
                        ),
                      ],
                      if (registrationNo.isNotEmpty) ...[
                        SizedBox(height: 8.h),
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 8.w,
                            vertical: 3.h,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(6.r),
                          ),
                          child: Text(
                            registrationNo,
                            style: TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: 11.sp,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.8,
                              color: Colors.white,
                            ),
                          ),
                        ),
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
}

/// The "how auto-bid works" explanation, as a tinted card with a brand accent.
class AutoBidHowItWorks extends StatelessWidget {
  final String text;
  const AutoBidHowItWorks({super.key, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(12.w, 12.h, 14.w, 12.h),
      decoration: BoxDecoration(
        color: AppColors.lightOrangeBackground,
        borderRadius: BorderRadius.circular(12.r),
        border: Border(
          left: BorderSide(color: AppColors.primary, width: 3.w),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.autorenew_rounded, size: 18.r, color: AppColors.primary),
          SizedBox(width: 10.w),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 12.5.sp,
                height: 1.45,
                color: AppColors.grey700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
