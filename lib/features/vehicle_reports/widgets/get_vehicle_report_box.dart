import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/extensions/context_extensions.dart';
import '../vehicle_report_flow.dart';

/// Slim "Get RC details" strip shown under Place Bid (auction) and in Buy & Sell
/// vehicle details, in the app's red theme. Tap -> tick RC / Challan /
/// Valuation -> pay -> report.
class GetVehicleReportBox extends StatelessWidget {
  const GetVehicleReportBox({
    super.key,
    required this.vehicleNumber,
    required this.source,
    this.sourceRef,
    this.margin,
    this.compact = false,
  });

  final String? vehicleNumber;
  final VehicleReportSource source;
  final String? sourceRef;
  final EdgeInsetsGeometry? margin;

  /// Kept for callers; the strip is always the low single-line style now.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final vn = vehicleNumber?.trim() ?? '';
    if (vn.isEmpty) return const SizedBox.shrink();
    final l10n = context.l10n;
    final radius = BorderRadius.circular(8.r);
    return Padding(
      padding: margin ?? EdgeInsets.zero,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: radius,
          onTap: () => VehicleReportFlow.start(context, vehicleNumber: vn, source: source, sourceRef: sourceRef),
          child: Ink(
            height: 34.h,
            padding: EdgeInsets.symmetric(horizontal: 10.w),
            decoration: BoxDecoration(
              color: AppColors.lightOrangeBackground,
              borderRadius: radius,
              border: Border.all(color: AppColors.primary.withValues(alpha: 0.35)),
            ),
            child: Row(
              children: [
                Icon(Icons.badge_outlined, color: AppColors.primary, size: 16.sp),
                SizedBox(width: 6.w),
                Text(
                  l10n.vrGetRcDetails,
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
                SizedBox(width: 6.w),
                Expanded(
                  child: Text(
                    l10n.vrBoxSubtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Montserrat',
                      fontSize: 10.sp,
                      fontWeight: FontWeight.w500,
                      color: AppColors.grey600,
                    ),
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: AppColors.primary, size: 18.sp),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
