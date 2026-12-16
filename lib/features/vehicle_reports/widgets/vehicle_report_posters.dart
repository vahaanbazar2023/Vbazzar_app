import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../core/constants/app_assets.dart';
import '../../../core/extensions/context_extensions.dart';
import '../models/vehicle_report_models.dart';
import '../vehicle_report_flow.dart';
import '../views/vehicle_number_sheet.dart';

/// Home poster for one report ("Get your RC details" or "Any pending challan?"),
/// sized like the home ad banners. Tap -> vehicle number -> pick reports (this
/// one ticked) -> pay -> report.
class VehicleReportPoster extends StatelessWidget {
  const VehicleReportPoster({super.key, required this.type});

  final VehicleReportType type;

  String get _asset => type == VehicleReportType.challan ? AppAssets.challanCheckPoster : AppAssets.rcDetailsPoster;

  Future<void> _open(BuildContext context) async {
    final l10n = context.l10n;
    final vn = await VehicleNumberSheet.show(
      context,
      title: type == VehicleReportType.challan ? l10n.vrCheckChallan : l10n.vrGetRcDetails,
    );
    if (vn == null || !context.mounted) return;
    await VehicleReportFlow.start(context, vehicleNumber: vn, preselect: {type});
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: type == VehicleReportType.challan ? context.l10n.vrCheckChallan : context.l10n.vrGetRcDetails,
      child: GestureDetector(
        onTap: () => _open(context),
        // Same frame as the home ad banners (_AdBanner): 16 side padding, 160 high, radius 6.
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6.r),
            child: SizedBox(
              height: 160.h,
              width: double.maxFinite,
              child: Image.asset(_asset, fit: BoxFit.cover, alignment: Alignment.center),
            ),
          ),
        ),
      ),
    );
  }
}
