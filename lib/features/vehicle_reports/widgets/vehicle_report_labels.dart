import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/extensions/context_extensions.dart';
import '../models/vehicle_report_models.dart';

String reportTitle(BuildContext context, VehicleReportType t) => switch (t) {
  VehicleReportType.rc => context.l10n.vrRcTitle,
  VehicleReportType.challan => context.l10n.vrChallanTitle,
  VehicleReportType.valuation => context.l10n.vrValuationTitle,
};

String reportSubtitle(BuildContext context, VehicleReportType t) => switch (t) {
  VehicleReportType.rc => context.l10n.vrRcDesc,
  VehicleReportType.challan => context.l10n.vrChallanDesc,
  VehicleReportType.valuation => context.l10n.vrValuationDesc,
};

IconData reportIcon(VehicleReportType t) => switch (t) {
  VehicleReportType.rc => Icons.badge_outlined,
  VehicleReportType.challan => Icons.receipt_long_outlined,
  VehicleReportType.valuation => Icons.currency_rupee,
};

Color reportColor(VehicleReportType t) => switch (t) {
  VehicleReportType.rc => AppColors.primary,
  VehicleReportType.challan => AppColors.secondaryDark,
  VehicleReportType.valuation => AppColors.primaryDark,
};

/// 49 -> "49", 1234.5 -> "1,234.50", 275000 -> "2,75,000".
String formatRupees(num v) {
  final whole = v == v.roundToDouble();
  return NumberFormat.decimalPattern(
    'en_IN',
  ).format(whole ? v.round() : double.parse(v.toStringAsFixed(2)));
}

String formatDay(DateTime d) => DateFormat('d MMM yyyy').format(d);

/// Label for an RC / challan / valuation field; unknown keys are humanised ("gross_vehicle_weight" -> "Gross vehicle weight").
String fieldLabel(BuildContext context, String key) {
  final l = context.l10n;
  final known = <String, String>{
    'owner_name': l.vrfOwnerName,
    'father_name': l.vrfFatherName,
    'present_address': l.vrfPresentAddress,
    'permanent_address': l.vrfPermanentAddress,
    'registration_number': l.vrfRegistrationNumber,
    'maker': l.vrfMaker,
    'model': l.vrfModel,
    'vehicle_class': l.vrfVehicleClass,
    'vehicle_category': l.vrfVehicleCategory,
    'body_type': l.vrfBodyType,
    'color': l.vrfColor,
    'fuel_type': l.vrfFuelType,
    'cubic_capacity': l.vrfCubicCapacity,
    'seating_capacity': l.vrfSeatingCapacity,
    'gross_vehicle_weight': l.vrfGrossWeight,
    'chassis_number': l.vrfChassisNumber,
    'engine_number': l.vrfEngineNumber,
    'manufactured_month_year': l.vrfManufactured,
    'registration_date': l.vrfRegistrationDate,
    'registered_at': l.vrfRegisteredAt,
    'rc_status': l.vrfRcStatus,
    'blacklist_status': l.vrfBlacklistStatus,
    'financier': l.vrfFinancier,
    'insurance_company': l.vrfInsuranceCompany,
    'insurance_policy_number': l.vrfInsurancePolicy,
    'insurance_upto': l.vrfInsuranceUpto,
    'fitness_upto': l.vrfFitnessUpto,
    'challan_number': l.vrfChallanNumber,
    'challan_date': l.vrfChallanDate,
    'challan_place': l.vrfChallanPlace,
    'offense_details': l.vrfOffence,
    'state': l.vrfState,
    'accused_name': l.vrfAccusedName,
    'court_name': l.vrfCourtName,
    'owner_count': l.vrfOwnerCount,
  };
  final hit = known[key];
  if (hit != null) return hit;
  final words = key.replaceAll('_', ' ').trim();
  return words.isEmpty ? key : words[0].toUpperCase() + words.substring(1);
}

/// A number plate chip: an IND strip in the brand red + the number.
class VehiclePlate extends StatelessWidget {
  const VehiclePlate({super.key, required this.number, this.large = false});
  final String number;
  final bool large;

  static String spaced(String n) {
    final m = RegExp(
      r'^([A-Z]{2})(\d{1,2})([A-Z]{0,3})(\d{1,4})$',
    ).firstMatch(n);
    if (m == null) return n;
    return [
      m[1],
      m[2],
      m[3],
      m[4],
    ].where((s) => s != null && s.isNotEmpty).join(' ');
  }

  @override
  Widget build(BuildContext context) {
    final h = large ? 44.h : 32.h;
    return Container(
      height: h,
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(6.r),
        border: Border.all(color: AppColors.black, width: 1.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: large ? 30.w : 24.w,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [AppColors.ctaGradientStart, AppColors.ctaGradientEnd],
              ),
              borderRadius: BorderRadius.horizontal(left: Radius.circular(4.r)),
            ),
            alignment: Alignment.bottomCenter,
            padding: EdgeInsets.only(bottom: 3.h),
            child: Text(
              'IND',
              style: TextStyle(
                color: AppColors.white,
                fontSize: large ? 8.sp : 7.sp,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 10.w),
            child: Text(
              spaced(number),
              style: TextStyle(
                fontSize: large ? 20.sp : 15.sp,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
