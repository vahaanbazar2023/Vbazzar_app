import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

  Future<void> _checkNew(String vn) async {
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
                child: GradientButton.filled(
                  text: l10n.retry,
                  onPressed: _load,
                ),
              ),
            ],
          ),
        ),
      );
    }
    final items = _items;
    if (items == null) return const Center(child: CircularProgressIndicator());
    final check = _CheckVehicleCard(onSubmit: _checkNew);
    if (items.isEmpty) {
      return ListView(
        padding: EdgeInsets.fromLTRB(
          16.w,
          16.h,
          16.w,
          24.h + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          check,
          Padding(
            padding: EdgeInsets.fromLTRB(16.w, 24.h, 16.w, 0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.badge_outlined,
                  size: 56.sp,
                  color: AppColors.grey400,
                ),
                SizedBox(height: 12.h),
                Text(
                  l10n.vrNoReportsYet,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w700,
                  ),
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
        ],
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
        padding: EdgeInsets.fromLTRB(
          16.w,
          16.h,
          16.w,
          24.h + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          check,
          Padding(
            padding: EdgeInsets.only(left: 2.w, bottom: 10.h),
            child: Text(
              l10n.vrMyReportsSubtitle,
              style: TextStyle(
                fontSize: 14.sp,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          for (final e in byVehicle.entries)
            _VehicleCard(
              vehicleNumber: e.key,
              purchases: e.value,
              onChanged: _load,
            ),
        ],
      ),
    );
  }
}

class _VehicleCard extends StatelessWidget {
  const _VehicleCard({
    required this.vehicleNumber,
    required this.purchases,
    required this.onChanged,
  });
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
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(14.r),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: VehiclePlate(number: vehicleNumber),
                ),
              ),
              SizedBox(width: 8.w),
              TextButton(
                onPressed: () async {
                  await VehicleReportFlow.start(
                    context,
                    vehicleNumber: vehicleNumber,
                  );
                  onChanged();
                },
                child: Text(
                  l10n.vrBuyMore,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                    fontSize: 12.sp,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 8.h),
          for (final p in purchases)
            _PurchaseRow(p: p, onOpen: () => _open(p, active)),
        ],
      ),
    );
  }

  void _open(VehicleReportPurchase p, List<VehicleReportType> active) {
    if (!p.active) {
      VehicleReportFlow.start(
        Get.context!,
        vehicleNumber: vehicleNumber,
        preselect: {if (p.type != null) p.type!},
      );
      return;
    }
    Get.to(
      () => VehicleReportView(
        vehicleNumber: vehicleNumber,
        types: active,
        initial: p.type ?? active.first,
      ),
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
    final color = type == null ? AppColors.primary : reportColor(type);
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
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8.r),
              ),
              child: Icon(
                type == null ? Icons.folder_copy_outlined : reportIcon(type),
                color: color,
                size: 18.sp,
              ),
            ),
            SizedBox(width: 10.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w700,
                    ),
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
                    style: TextStyle(
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w700,
                      color: AppColors.successDark,
                    ),
                  ),
                  if (p.accessUntil != null)
                    Text(
                      l10n.vrValidTill(formatDay(p.accessUntil!.toLocal())),
                      style: TextStyle(
                        fontSize: 10.sp,
                        color: AppColors.grey600,
                      ),
                    ),
                ],
              )
            else
              Text(
                l10n.vrExpired,
                style: TextStyle(
                  fontSize: 12.sp,
                  fontWeight: FontWeight.w700,
                  color: AppColors.grey600,
                ),
              ),
            Icon(Icons.chevron_right, color: AppColors.grey500, size: 20.sp),
          ],
        ),
      ),
    );
  }
}

/// Top of Vehicle RC: type a number straight into a plate-style box and go.
/// Replaces the old floating "Check a vehicle" button.
class _CheckVehicleCard extends StatefulWidget {
  const _CheckVehicleCard({required this.onSubmit});
  final Future<void> Function(String vehicleNumber) onSubmit;

  @override
  State<_CheckVehicleCard> createState() => _CheckVehicleCardState();
}

class _CheckVehicleCardState extends State<_CheckVehicleCard> {
  final _ctrl = TextEditingController();
  final _focus = FocusNode();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final vn = normalizeVehicleNumber(_ctrl.text);
    if (!isValidVehicleNumber(vn)) {
      setState(() => _error = context.l10n.vrInvalidNumber);
      return;
    }
    _focus.unfocus();
    setState(() => _busy = true);
    try {
      await widget.onSubmit(vn);
      if (mounted) _ctrl.clear();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Container(
      key: const Key('vrCheckVehicleCard'),
      margin: EdgeInsets.only(bottom: 18.h),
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
                    Icon(
                      Icons.manage_search_rounded,
                      color: const Color(0xFFFFD976),
                      size: 22.r,
                    ),
                    SizedBox(width: 8.w),
                    Expanded(
                      child: Text(
                        l10n.vrCheckVehicle,
                        style: TextStyle(
                          color: AppColors.white,
                          fontSize: 17.sp,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 2.h),
                Text(
                  l10n.vrBoxSubtitle,
                  style: TextStyle(
                    color: AppColors.white.withValues(alpha: 0.85),
                    fontSize: 12.sp,
                  ),
                ),
                SizedBox(height: 14.h),
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 50.h,
                        decoration: BoxDecoration(
                          color: AppColors.white,
                          borderRadius: BorderRadius.circular(10.r),
                          border: Border.all(
                            color: _error != null
                                ? const Color(0xFFFFD976)
                                : AppColors.white,
                            width: 2,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 30.w,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    AppColors.ctaGradientStart,
                                    AppColors.ctaGradientEnd,
                                  ],
                                ),
                                borderRadius: BorderRadius.horizontal(
                                  left: Radius.circular(8.r),
                                ),
                              ),
                              alignment: Alignment.bottomCenter,
                              padding: EdgeInsets.only(bottom: 5.h),
                              child: Text(
                                'IND',
                                style: TextStyle(
                                  color: AppColors.white,
                                  fontSize: 8.sp,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Expanded(
                              child: TextField(
                                key: const Key('vrCheckVehicleInput'),
                                controller: _ctrl,
                                focusNode: _focus,
                                enabled: !_busy,
                                textCapitalization:
                                    TextCapitalization.characters,
                                textInputAction: TextInputAction.search,
                                autocorrect: false,
                                enableSuggestions: false,
                                inputFormatters: [
                                  FilteringTextInputFormatter.allow(
                                    RegExp(r'[A-Za-z0-9 ]'),
                                  ),
                                  LengthLimitingTextInputFormatter(14),
                                  TextInputFormatter.withFunction(
                                    (o, n) =>
                                        n.copyWith(text: n.text.toUpperCase()),
                                  ),
                                ],
                                style: TextStyle(
                                  fontSize: 18.sp,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.4,
                                  color: AppColors.textPrimary,
                                ),
                                decoration: InputDecoration(
                                  isDense: true,
                                  filled: false,
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  disabledBorder: InputBorder.none,
                                  contentPadding: EdgeInsets.symmetric(
                                    horizontal: 12.w,
                                  ),
                                  hintText: 'MH 12 AB 1234',
                                  hintStyle: TextStyle(
                                    fontSize: 16.sp,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 1.2,
                                    color: AppColors.grey400,
                                  ),
                                ),
                                onChanged: (_) {
                                  if (_error != null)
                                    setState(() => _error = null);
                                },
                                onSubmitted: (_) => _submit(),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(width: 10.w),
                    Semantics(
                      button: true,
                      label: l10n.vrContinue,
                      child: Material(
                        color: AppColors.white,
                        shape: const CircleBorder(),
                        child: InkWell(
                          key: const Key('vrCheckVehicleGo'),
                          customBorder: const CircleBorder(),
                          onTap: _busy ? null : _submit,
                          child: SizedBox(
                            width: 50.h,
                            height: 50.h,
                            child: Center(
                              child: _busy
                                  ? SizedBox(
                                      width: 20.r,
                                      height: 20.r,
                                      child: const CircularProgressIndicator(
                                        strokeWidth: 2.4,
                                        color: AppColors.primary,
                                      ),
                                    )
                                  : Icon(
                                      Icons.arrow_forward_rounded,
                                      color: AppColors.primary,
                                      size: 24.r,
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                if (_error != null) ...[
                  SizedBox(height: 6.h),
                  Row(
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        size: 14.r,
                        color: const Color(0xFFFFD976),
                      ),
                      SizedBox(width: 4.w),
                      Expanded(
                        child: Text(
                          _error!,
                          style: TextStyle(
                            color: AppColors.white,
                            fontSize: 11.5.sp,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
