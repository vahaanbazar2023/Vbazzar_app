import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/design_system/molecules/gradient_button.dart';
import '../../../core/design_system/templates/app_layout.dart';
import '../../../core/extensions/context_extensions.dart';
import '../data/vehicle_report_service.dart';
import '../models/vehicle_report_models.dart';
import '../widgets/vehicle_report_labels.dart';

/// Shows the bought reports of one vehicle, one tab per report.
class VehicleReportView extends StatefulWidget {
  const VehicleReportView({
    super.key,
    required this.vehicleNumber,
    required this.types,
    required this.initial,
    this.justPaid = false,
  });

  final String vehicleNumber;
  final List<VehicleReportType> types;
  final VehicleReportType initial;

  /// Right after PayU: the backend may take a moment to mark the payment, so a
  /// "not bought" answer is retried a few times before it is shown.
  final bool justPaid;

  @override
  State<VehicleReportView> createState() => _VehicleReportViewState();
}

class _VehicleReportViewState extends State<VehicleReportView> {
  late final List<VehicleReportType> _types;
  late VehicleReportType _current;

  @override
  void initState() {
    super.initState();
    _types = [
      for (final t in VehicleReportType.values)
        if (widget.types.contains(t) || t == widget.initial) t,
    ];
    _current = widget.initial;
  }

  @override
  Widget build(BuildContext context) {
    return AppLayout(
      title: context.l10n.vrReportTitle,
      showBack: true,
      showBottomNav: false,
      bodyColor: AppColors.grey100,
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: AppColors.white,
            padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 12.h),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                VehiclePlate(number: widget.vehicleNumber, large: true),
                if (_types.length > 1) ...[
                  SizedBox(height: 12.h),
                  Row(
                    children: [
                      for (final t in _types) ...[
                        Expanded(
                          child: _TabChip(
                            label: reportTitle(context, t),
                            icon: reportIcon(t),
                            selected: t == _current,
                            onTap: () => setState(() => _current = t),
                          ),
                        ),
                        if (t != _types.last) SizedBox(width: 8.w),
                      ],
                    ],
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            child: _ReportBody(
              key: ValueKey(_current),
              vehicleNumber: widget.vehicleNumber,
              type: _current,
              justPaid: widget.justPaid,
            ),
          ),
        ],
      ),
    );
  }
}

class _TabChip extends StatelessWidget {
  const _TabChip({required this.label, required this.icon, required this.selected, required this.onTap});
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(20.r),
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(vertical: 8.h, horizontal: 6.w),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : AppColors.grey100,
          borderRadius: BorderRadius.circular(20.r),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 14.sp, color: selected ? AppColors.white : AppColors.grey700),
            SizedBox(width: 4.w),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.sp,
                  fontWeight: FontWeight.w700,
                  color: selected ? AppColors.white : AppColors.grey700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReportBody extends StatefulWidget {
  const _ReportBody({super.key, required this.vehicleNumber, required this.type, required this.justPaid});
  final String vehicleNumber;
  final VehicleReportType type;
  final bool justPaid;

  @override
  State<_ReportBody> createState() => _ReportBodyState();
}

class _ReportBodyState extends State<_ReportBody> {
  final _service = VehicleReportService();
  VehicleReportResult? _result;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final tries = widget.justPaid ? 6 : 1;
    for (var i = 0; i < tries; i++) {
      try {
        final r = await _service.report(widget.vehicleNumber, widget.type);
        if (!mounted) return;
        setState(() {
          _result = r;
          _loading = false;
        });
        return;
      } on VehicleReportException catch (e) {
        if (e.notPurchased && i < tries - 1) {
          await Future<void>.delayed(const Duration(seconds: 2));
          if (!mounted) return;
          continue;
        }
        if (!mounted) return;
        setState(() {
          _error = e.notPurchased && widget.justPaid ? context.l10n.vrPaymentPending : e.message;
          _loading = false;
        });
        return;
      } catch (_) {
        if (!mounted) return;
        setState(() {
          _error = context.l10n.vrSomethingWrong;
          _loading = false;
        });
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return _Message(icon: Icons.error_outline, text: _error!, onRetry: _load);
    final r = _result!;
    if (r.status == 'unavailable') {
      return _Message(icon: Icons.cloud_off_outlined, text: r.message ?? l10n.vrUnavailable, onRetry: _load);
    }
    if (!r.found) {
      return _Message(icon: Icons.search_off, text: r.message ?? l10n.vrNotFound(reportTitle(context, r.type)));
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 32.h + MediaQuery.paddingOf(context).bottom),
        children: [
          ...switch (r.type) {
            VehicleReportType.rc => _rc(context, r.data),
            VehicleReportType.challan => _challan(context, r.data),
            VehicleReportType.valuation => _valuation(context, r.data),
          },
          if (r.fetchedAt != null) ...[
            SizedBox(height: 12.h),
            Text(
              r.stale
                  ? l10n.vrUpdatedOnStale(formatDay(r.fetchedAt!.toLocal()))
                  : l10n.vrUpdatedOn(formatDay(r.fetchedAt!.toLocal())),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11.sp, color: AppColors.grey600),
            ),
          ],
        ],
      ),
    );
  }

  // ── RC ──────────────────────────────────────────────────────────────────
  static const _rcGroups = <String, List<String>>{
    'owner': ['owner_name', 'father_name', 'present_address', 'permanent_address'],
    'vehicle': [
      'registration_number',
      'maker',
      'model',
      'vehicle_class',
      'vehicle_category',
      'body_type',
      'color',
      'fuel_type',
      'cubic_capacity',
      'seating_capacity',
      'gross_vehicle_weight',
      'chassis_number',
      'engine_number',
      'manufactured_month_year',
    ],
    'registration': [
      'registration_date',
      'registered_at',
      'rc_status',
      'blacklist_status',
      'financier',
      'insurance_company',
      'insurance_policy_number',
      'insurance_upto',
      'fitness_upto',
    ],
  };

  List<Widget> _rc(BuildContext context, Map<String, dynamic> d) {
    final l10n = context.l10n;
    final used = {for (final g in _rcGroups.values) ...g, 'rc_found', 'client_id'};
    final others = [
      for (final e in d.entries)
        if (!used.contains(e.key) && _shown(e.value)) e.key,
    ];
    final title = [d['maker'], d['model']].where(_shown).join(' · ');
    return [
      if (title.isNotEmpty)
        _Headline(icon: Icons.directions_car_outlined, title: title, subtitle: _s(d['vehicle_class'])),
      _Section(title: l10n.vrOwnerSection, data: d, keys: _rcGroups['owner']!),
      _Section(title: l10n.vrVehicleSection, data: d, keys: _rcGroups['vehicle']!),
      _Section(title: l10n.vrRegistrationSection, data: d, keys: _rcGroups['registration']!),
      if (others.isNotEmpty) _Section(title: l10n.vrOtherSection, data: d, keys: others),
    ];
  }

  // ── Challan ─────────────────────────────────────────────────────────────
  List<Widget> _challan(BuildContext context, Map<String, dynamic> d) {
    final l10n = context.l10n;
    final list = [
      for (final c in (d['challan_details'] is List ? d['challan_details'] as List : const []))
        if (c is Map) Map<String, dynamic>.from(c),
    ];
    bool isPending(Map<String, dynamic> c) {
      final s = _s(c['challan_status']).toLowerCase();
      return s.isEmpty || s.contains('pending') || s.contains('unpaid');
    }

    final pending = list.where(isPending).toList();
    final pendingAmount = pending.fold<double>(0, (sum, c) => sum + (double.tryParse(_s(c['amount'])) ?? 0));
    return [
      Container(
        padding: EdgeInsets.all(16.w),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: pending.isEmpty
                ? [AppColors.successDark, AppColors.success]
                : [AppColors.ctaGradientStart, AppColors.ctaGradientEnd],
          ),
          borderRadius: BorderRadius.circular(14.r),
        ),
        child: Row(
          children: [
            Icon(
              pending.isEmpty ? Icons.verified_outlined : Icons.warning_amber_rounded,
              color: AppColors.white,
              size: 32.sp,
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    pending.isEmpty ? l10n.vrNoPendingChallans : l10n.vrPendingChallans(pending.length),
                    style: TextStyle(color: AppColors.white, fontSize: 16.sp, fontWeight: FontWeight.w800),
                  ),
                  SizedBox(height: 2.h),
                  Text(
                    pending.isEmpty
                        ? l10n.vrTotalChallans(list.length)
                        : l10n.vrPendingAmount(formatRupees(pendingAmount)),
                    style: TextStyle(color: AppColors.white.withValues(alpha: 0.9), fontSize: 12.sp),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      SizedBox(height: 12.h),
      if (list.isEmpty) _Message(icon: Icons.verified_outlined, text: l10n.vrNoChallans, compact: true),
      for (final c in list) _ChallanCard(c: c, pending: isPending(c)),
    ];
  }

  // ── Valuation ───────────────────────────────────────────────────────────
  List<Widget> _valuation(BuildContext context, Map<String, dynamic> d) {
    final l10n = context.l10n;
    Map<String, dynamic> m(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : const {};
    final value = m(d['current_valuation']);
    final summary = m(d['vehicle_summary']);
    final vehicle = m(d['vehicle']);
    final dep = m(d['depreciation']);
    num? n(dynamic v) => v is num ? v : num.tryParse(_s(v));
    final expected = n(value['expected']);
    final low = n(value['low']);
    final high = n(value['high']);
    final confidence = n(d['confidence']);
    final factors = [for (final f in (d['key_factors'] is List ? d['key_factors'] as List : const [])) _s(f)];
    final assumptions = [for (final f in (d['assumptions'] is List ? d['assumptions'] as List : const [])) _s(f)];
    final title = [summary['maker'], summary['model'], summary['variant']].where(_shown).join(' ');
    return [
      Container(
        padding: EdgeInsets.all(18.w),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFF14532D), Color(0xFF15803D)]),
          borderRadius: BorderRadius.circular(14.r),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (title.isNotEmpty)
              Text(
                title,
                style: TextStyle(color: AppColors.white, fontSize: 14.sp, fontWeight: FontWeight.w600),
              ),
            SizedBox(height: 6.h),
            Text(
              l10n.vrEstimatedValue,
              style: TextStyle(color: AppColors.white.withValues(alpha: 0.85), fontSize: 12.sp),
            ),
            Text(
              expected == null ? '—' : '₹${formatRupees(expected)}',
              style: TextStyle(color: AppColors.white, fontSize: 30.sp, fontWeight: FontWeight.w800),
            ),
            if (low != null && high != null)
              Text(
                l10n.vrValueRange(formatRupees(low), formatRupees(high)),
                style: TextStyle(color: AppColors.white, fontSize: 13.sp, fontWeight: FontWeight.w600),
              ),
            if (confidence != null) ...[
              SizedBox(height: 10.h),
              Text(
                l10n.vrConfidence('${(confidence * 100).round()}'),
                style: TextStyle(color: AppColors.white.withValues(alpha: 0.85), fontSize: 11.sp),
              ),
              SizedBox(height: 4.h),
              ClipRRect(
                borderRadius: BorderRadius.circular(4.r),
                child: LinearProgressIndicator(
                  value: confidence.toDouble().clamp(0, 1),
                  minHeight: 6.h,
                  backgroundColor: AppColors.white.withValues(alpha: 0.25),
                  valueColor: const AlwaysStoppedAnimation(AppColors.white),
                ),
              ),
            ],
          ],
        ),
      ),
      SizedBox(height: 8.h),
      Text(
        l10n.vrValuationDisclaimer,
        style: TextStyle(fontSize: 11.sp, color: AppColors.grey600),
      ),
      SizedBox(height: 12.h),
      _Section(
        title: l10n.vrVehicleSection,
        data: {
          ...vehicle,
          'registration_year': summary['registration_year'],
          'age_years': summary['age_years'],
          'estimated_original_ex_showroom': n(d['estimated_original_ex_showroom']) == null
              ? null
              : '₹${formatRupees(n(d['estimated_original_ex_showroom'])!)}',
          'total_depreciation_percent': dep['total_depreciation_percent'] == null
              ? null
              : '${dep['total_depreciation_percent']}%',
        },
        keys: const [
          'rc_number',
          'owner_name',
          'maker',
          'model',
          'fuel_type',
          'registration_date',
          'registration_year',
          'age_years',
          'owner_count',
          'estimated_original_ex_showroom',
          'total_depreciation_percent',
        ],
        labels: {
          'rc_number': l10n.vrfRegistrationNumber,
          'registration_year': l10n.vrfRegistrationYear,
          'age_years': l10n.vrfAgeYears,
          'estimated_original_ex_showroom': l10n.vrfOriginalPrice,
          'total_depreciation_percent': l10n.vrfDepreciation,
        },
      ),
      if (factors.isNotEmpty) _Bullets(title: l10n.vrKeyFactors, items: factors),
      if (assumptions.isNotEmpty) _Bullets(title: l10n.vrAssumptions, items: assumptions),
    ];
  }
}

bool _shown(dynamic v) => v != null && v is! Map && v is! List && v.toString().trim().isNotEmpty;
String _s(dynamic v) => v == null ? '' : v.toString().trim();

class _Headline extends StatelessWidget {
  const _Headline({required this.icon, required this.title, required this.subtitle});
  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.only(bottom: 12.h),
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF1E3A8A), Color(0xFF1E40AF)]),
        borderRadius: BorderRadius.circular(14.r),
      ),
      child: Row(
        children: [
          Icon(icon, color: AppColors.white, size: 30.sp),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(color: AppColors.white, fontSize: 16.sp, fontWeight: FontWeight.w800),
                ),
                if (subtitle.isNotEmpty)
                  Text(
                    subtitle,
                    style: TextStyle(color: AppColors.white.withValues(alpha: 0.85), fontSize: 12.sp),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.data, required this.keys, this.labels = const {}});
  final String title;
  final Map<String, dynamic> data;
  final List<String> keys;
  final Map<String, String> labels;

  @override
  Widget build(BuildContext context) {
    final rows = [
      for (final k in keys)
        if (_shown(data[k])) k,
    ];
    if (rows.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: EdgeInsets.only(bottom: 12.h),
      decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(14.r)),
      padding: EdgeInsets.fromLTRB(14.w, 12.h, 14.w, 4.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w800, color: AppColors.primary),
          ),
          SizedBox(height: 6.h),
          for (final k in rows)
            Container(
              padding: EdgeInsets.symmetric(vertical: 8.h),
              decoration: BoxDecoration(
                border: k == rows.last ? null : const Border(bottom: BorderSide(color: AppColors.grey200)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 130.w,
                    child: Text(
                      labels[k] ?? fieldLabel(context, k),
                      style: TextStyle(fontSize: 12.sp, color: AppColors.grey600),
                    ),
                  ),
                  Expanded(
                    child: SelectableText(
                      _s(data[k]),
                      style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.w600),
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

class _ChallanCard extends StatelessWidget {
  const _ChallanCard({required this.c, required this.pending});
  final Map<String, dynamic> c;
  final bool pending;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final status = _s(c['challan_status']);
    final offences = [
      for (final o in (c['offense_details_list'] is List ? c['offense_details_list'] as List : const []))
        if (o is Map && _shown(o['offense_name'])) _s(o['offense_name']),
    ];
    if (offences.isEmpty && _shown(c['offense_details'])) offences.add(_s(c['offense_details']));
    final color = pending ? AppColors.primary : AppColors.successDark;
    return Container(
      margin: EdgeInsets.only(bottom: 10.h),
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(14.r),
        border: Border(left: BorderSide(color: color, width: 4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _shown(c['amount']) ? '₹${formatRupees(num.tryParse(_s(c['amount'])) ?? 0)}' : '—',
                  style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.w800),
                ),
              ),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20.r),
                ),
                child: Text(
                  status.isEmpty ? l10n.vrPending : status,
                  style: TextStyle(fontSize: 11.sp, fontWeight: FontWeight.w700, color: color),
                ),
              ),
            ],
          ),
          if (offences.isNotEmpty) ...[
            SizedBox(height: 6.h),
            for (final o in offences)
              Text(
                '• $o',
                style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.w600),
              ),
          ],
          SizedBox(height: 8.h),
          Wrap(
            spacing: 14.w,
            runSpacing: 4.h,
            children: [
              for (final k in ['challan_date', 'challan_number', 'challan_place', 'state', 'court_name'])
                if (_shown(c[k]))
                  Text(
                    '${fieldLabel(context, k)}: ${_s(c[k])}',
                    style: TextStyle(fontSize: 11.sp, color: AppColors.grey600),
                  ),
              if (c['court_challan'] == true)
                Text(
                  l10n.vrCourtChallan,
                  style: TextStyle(fontSize: 11.sp, fontWeight: FontWeight.w700, color: AppColors.primary),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Bullets extends StatelessWidget {
  const _Bullets({required this.title, required this.items});
  final String title;
  final List<String> items;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.only(bottom: 12.h),
      width: double.infinity,
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(14.r)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w800, color: AppColors.primary),
          ),
          SizedBox(height: 6.h),
          for (final i in items)
            Padding(
              padding: EdgeInsets.symmetric(vertical: 3.h),
              child: Text('• $i', style: TextStyle(fontSize: 13.sp)),
            ),
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text, this.onRetry, this.compact = false});
  final IconData icon;
  final String text;
  final VoidCallback? onRetry;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final body = Padding(
      padding: EdgeInsets.all(24.w),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 48.sp, color: AppColors.grey500),
          SizedBox(height: 12.h),
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14.sp, color: AppColors.grey700),
          ),
          if (onRetry != null) ...[
            SizedBox(height: 16.h),
            SizedBox(
              width: 160.w,
              child: GradientButton.filled(text: context.l10n.retry, onPressed: onRetry),
            ),
          ],
        ],
      ),
    );
    return compact ? body : Center(child: body);
  }
}
