import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/design_system/molecules/gradient_button.dart';
import '../../../core/design_system/templates/app_layout.dart';
import '../../../core/extensions/context_extensions.dart';
import '../data/vehicle_report_service.dart';
import '../models/vehicle_report_models.dart';
import '../vehicle_report_flow.dart';
import '../widgets/vehicle_report_labels.dart';
import 'vehicle_number_sheet.dart';
import 'vehicle_report_view.dart';

/// Profile -> Vehicle RC: every report the user bought (or was given), newest
/// first, grouped by vehicle. Tap a vehicle to open its reports.
class MyVehicleReportsView extends StatefulWidget {
  const MyVehicleReportsView({super.key});

  @override
  State<MyVehicleReportsView> createState() => _MyVehicleReportsViewState();
}

class _MyVehicleReportsViewState extends State<MyVehicleReportsView> {
  final _service = VehicleReportService();
  List<VehicleReportPurchase>? _items;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final items = await _service.myPurchases();
      if (mounted) setState(() => _items = items);
    } on VehicleReportException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = context.l10n.vrSomethingWrong);
    }
  }

  Future<void> _checkNew() async {
    final vn = await VehicleNumberSheet.show(context, title: context.l10n.vrCheckVehicle);
    if (vn == null || !mounted) return;
    await VehicleReportFlow.start(context, vehicleNumber: vn);
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AppLayout(
      title: l10n.vrMyReportsTitle,
      showBack: true,
      bodyColor: AppColors.grey100,
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.white,
        onPressed: _checkNew,
        icon: const Icon(Icons.add),
        label: Text(l10n.vrCheckVehicle),
      ),
      body: _body(context),
    );
  }

  Widget _body(BuildContext context) {
    final l10n = context.l10n;
    if (_error != null) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(24.w),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, textAlign: TextAlign.center),
              SizedBox(height: 12.h),
              SizedBox(
                width: 160.w,
                child: GradientButton.filled(text: l10n.retry, onPressed: _load),
              ),
            ],
          ),
        ),
      );
    }
    final items = _items;
    if (items == null) return const Center(child: CircularProgressIndicator());
    if (items.isEmpty) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(32.w),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.badge_outlined, size: 56.sp, color: AppColors.grey400),
              SizedBox(height: 12.h),
              Text(
                l10n.vrNoReportsYet,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.w700),
              ),
              SizedBox(height: 4.h),
              Text(
                l10n.vrNoReportsHint,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.sp, color: AppColors.grey600),
              ),
            ],
          ),
        ),
      );
    }
    // Group by vehicle, keeping the newest first.
    final byVehicle = <String, List<VehicleReportPurchase>>{};
    for (final p in items) {
      byVehicle.putIfAbsent(p.vehicleNumber, () => []).add(p);
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 96.h + MediaQuery.paddingOf(context).bottom),
        children: [
          for (final e in byVehicle.entries) _VehicleCard(vehicleNumber: e.key, purchases: e.value, onChanged: _load),
        ],
      ),
    );
  }
}

class _VehicleCard extends StatelessWidget {
  const _VehicleCard({required this.vehicleNumber, required this.purchases, required this.onChanged});
  final String vehicleNumber;
  final List<VehicleReportPurchase> purchases;
  final VoidCallback onChanged;

  List<VehicleReportType> get _activeTypes {
    final s = <VehicleReportType>{};
    for (final p in purchases.where((p) => p.active)) {
      if (p.type == null) {
        s.addAll(VehicleReportType.values);
      } else {
        s.add(p.type!);
      }
    }
    return [
      for (final t in VehicleReportType.values)
        if (s.contains(t)) t,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final active = _activeTypes;
    return Container(
      margin: EdgeInsets.only(bottom: 12.h),
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(14.r)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              VehiclePlate(number: vehicleNumber),
              const Spacer(),
              TextButton(
                onPressed: () async {
                  await VehicleReportFlow.start(context, vehicleNumber: vehicleNumber);
                  onChanged();
                },
                child: Text(
                  l10n.vrBuyMore,
                  style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.primary, fontSize: 12.sp),
                ),
              ),
            ],
          ),
          SizedBox(height: 8.h),
          for (final p in purchases) _PurchaseRow(p: p, onOpen: () => _open(p, active)),
        ],
      ),
    );
  }

  void _open(VehicleReportPurchase p, List<VehicleReportType> active) {
    if (!p.active) {
      VehicleReportFlow.start(Get.context!, vehicleNumber: vehicleNumber, preselect: {if (p.type != null) p.type!});
      return;
    }
    Get.to(
      () => VehicleReportView(vehicleNumber: vehicleNumber, types: active, initial: p.type ?? active.first),
      transition: Transition.rightToLeft,
    );
  }
}

class _PurchaseRow extends StatelessWidget {
  const _PurchaseRow({required this.p, required this.onOpen});
  final VehicleReportPurchase p;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final type = p.type;
    final title = type == null ? l10n.vrAllReports : reportTitle(context, type);
    final color = type == null ? AppColors.info : reportColor(type);
    final meta = [
      if (p.paidAt != null) formatDay(p.paidAt!.toLocal()),
      p.isGift ? l10n.vrFree : '₹${formatRupees(p.amount)}',
    ].join(' · ');
    return InkWell(
      onTap: onOpen,
      borderRadius: BorderRadius.circular(10.r),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 8.h),
        child: Row(
          children: [
            Container(
              width: 34.w,
              height: 34.w,
              decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8.r)),
              child: Icon(type == null ? Icons.folder_copy_outlined : reportIcon(type), color: color, size: 18.sp),
            ),
            SizedBox(width: 10.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w700),
                  ),
                  Text(
                    meta,
                    style: TextStyle(fontSize: 11.sp, color: AppColors.grey600),
                  ),
                ],
              ),
            ),
            if (p.active)
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    l10n.vrViewReport,
                    style: TextStyle(fontSize: 12.sp, fontWeight: FontWeight.w700, color: AppColors.successDark),
                  ),
                  if (p.accessUntil != null)
                    Text(
                      l10n.vrValidTill(formatDay(p.accessUntil!.toLocal())),
                      style: TextStyle(fontSize: 10.sp, color: AppColors.grey600),
                    ),
                ],
              )
            else
              Text(
                l10n.vrExpired,
                style: TextStyle(fontSize: 12.sp, fontWeight: FontWeight.w700, color: AppColors.grey600),
              ),
            Icon(Icons.chevron_right, color: AppColors.grey500, size: 20.sp),
          ],
        ),
      ),
    );
  }
}
