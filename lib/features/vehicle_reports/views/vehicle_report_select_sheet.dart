import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/design_system/molecules/gradient_button.dart';
import '../../../core/extensions/context_extensions.dart';
import '../models/vehicle_report_models.dart';
import '../widgets/vehicle_report_labels.dart';

/// What the user picked: reports to buy, or one bought report to open.
class VehicleReportChoice {
  final Set<VehicleReportType> buy;
  final VehicleReportType? viewOnly;
  const VehicleReportChoice.buy(this.buy) : viewOnly = null;
  const VehicleReportChoice.view(VehicleReportType this.viewOnly) : buy = const {};
}

/// Tick RC / Challan / Valuation; the total is the sum of the ticked prices.
/// Bought reports show "Purchased" with a View button instead of a tick.
class VehicleReportSelectSheet extends StatefulWidget {
  const VehicleReportSelectSheet({super.key, required this.status, this.preselect});

  final VehicleReportStatus status;
  final Set<VehicleReportType>? preselect;

  static Future<VehicleReportChoice?> show(
    BuildContext context, {
    required VehicleReportStatus status,
    Set<VehicleReportType>? preselect,
  }) {
    return showDialog<VehicleReportChoice>(
      context: context,
      builder: (_) => VehicleReportSelectSheet(status: status, preselect: preselect),
    );
  }

  @override
  State<VehicleReportSelectSheet> createState() => _VehicleReportSelectSheetState();
}

class _VehicleReportSelectSheetState extends State<VehicleReportSelectSheet> {
  late final Set<VehicleReportType> _selected;
  // Ignore Pay for a moment after opening: a double tap on the previous
  // Continue button lands right where Pay is.
  final _openedAt = DateTime.now();

  @override
  void initState() {
    super.initState();
    final buyable = {
      for (final o in widget.status.offers.values)
        if (o.available && !o.purchased) o.type,
    };
    final pre = widget.preselect ?? {VehicleReportType.rc};
    _selected = pre.intersection(buyable);
    if (_selected.isEmpty && buyable.isNotEmpty && widget.preselect == null) {
      _selected.add(buyable.first);
    }
  }

  double get _total => _selected.fold(0, (sum, t) => sum + (widget.status.offers[t]?.price ?? 0));

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final offers = [
      for (final t in VehicleReportType.values)
        if (widget.status.offers[t] != null) widget.status.offers[t]!,
    ];
    return Dialog(
      backgroundColor: AppColors.white,
      surfaceTintColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 24.h),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20.r)),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(18.w, 8.h, 8.w, 18.h),
        child: Padding(
          padding: EdgeInsets.only(right: 10.w),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _DialogHeader(title: l10n.vrSheetTitle),
              SizedBox(height: 2.h),
              VehiclePlate(number: widget.status.vehicleNumber),
              SizedBox(height: 16.h),
              for (final o in offers) ...[
                _OfferTile(
                  offer: o,
                  selected: _selected.contains(o.type),
                  onToggle: () => setState(() {
                    if (!_selected.remove(o.type)) _selected.add(o.type);
                  }),
                  onView: () => Navigator.of(context).pop(VehicleReportChoice.view(o.type)),
                ),
                SizedBox(height: 10.h),
              ],
              SizedBox(height: 4.h),
              Text(
                l10n.vrAccessFor(widget.status.accessDays),
                style: TextStyle(fontSize: 12.sp, color: AppColors.grey600),
              ),
              SizedBox(height: 14.h),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.vrTotal,
                          style: TextStyle(fontSize: 12.sp, color: AppColors.grey600),
                        ),
                        Text(
                          '₹${formatRupees(_total)}',
                          style: TextStyle(fontSize: 20.sp, fontWeight: FontWeight.w800, color: AppColors.primary),
                        ),
                      ],
                    ),
                  ),
                  GradientButton.filled(
                    text: _selected.isEmpty ? l10n.vrSelectReport : l10n.vrPayAmount(formatRupees(_total)),
                    width: 140.w,
                    height: 40.h,
                    fontSize: 15.sp,
                    onPressed: _selected.isEmpty
                        ? null
                        : () {
                            if (DateTime.now().difference(_openedAt) < const Duration(milliseconds: 700)) return;
                            Navigator.of(context).pop(VehicleReportChoice.buy({..._selected}));
                          },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Title + close button used at the top of the report dialogs.
class _DialogHeader extends StatelessWidget {
  const _DialogHeader({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(top: 10.h),
            child: Text(
              title,
              style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.w700),
            ),
          ),
        ),
        Transform.translate(
          offset: Offset(10.w, 0),
          child: IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: Icon(Icons.close_rounded, color: AppColors.grey600, size: 22.sp),
            tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
          ),
        ),
      ],
    );
  }
}

class _OfferTile extends StatelessWidget {
  const _OfferTile({required this.offer, required this.selected, required this.onToggle, required this.onView});

  final VehicleReportOffer offer;
  final bool selected;
  final VoidCallback onToggle;
  final VoidCallback onView;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final enabled = offer.available && !offer.purchased;
    final active = selected && enabled;
    return Opacity(
      opacity: offer.available || offer.purchased ? 1 : 0.5,
      child: InkWell(
        borderRadius: BorderRadius.circular(12.r),
        onTap: offer.purchased ? onView : (enabled ? onToggle : null),
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 12.h),
          decoration: BoxDecoration(
            color: active ? AppColors.primary.withValues(alpha: 0.06) : AppColors.grey50,
            borderRadius: BorderRadius.circular(12.r),
            border: Border.all(color: active ? AppColors.primary : AppColors.grey200, width: active ? 1.5 : 1),
          ),
          child: Row(
            children: [
              Container(
                width: 40.w,
                height: 40.w,
                decoration: BoxDecoration(
                  color: reportColor(offer.type).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10.r),
                ),
                child: Icon(reportIcon(offer.type), color: reportColor(offer.type), size: 22.sp),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      reportTitle(context, offer.type),
                      style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.w700),
                    ),
                    SizedBox(height: 2.h),
                    Text(
                      reportSubtitle(context, offer.type),
                      style: TextStyle(fontSize: 12.sp, color: AppColors.grey600),
                    ),
                  ],
                ),
              ),
              SizedBox(width: 8.w),
              if (offer.purchased)
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
                  decoration: BoxDecoration(
                    color: AppColors.successBackground,
                    borderRadius: BorderRadius.circular(20.r),
                  ),
                  child: Text(
                    l10n.vrViewReport,
                    style: TextStyle(fontSize: 12.sp, fontWeight: FontWeight.w700, color: AppColors.successDark),
                  ),
                )
              else if (!offer.available)
                Text(
                  l10n.vrNotAvailable,
                  style: TextStyle(fontSize: 12.sp, color: AppColors.grey600),
                )
              else ...[
                Text(
                  '₹${formatRupees(offer.price)}',
                  style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.w800),
                ),
                Checkbox(
                  value: selected,
                  activeColor: AppColors.primary,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: VisualDensity.compact,
                  onChanged: (_) => onToggle(),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
