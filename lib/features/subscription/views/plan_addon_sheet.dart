import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/extensions/context_extensions.dart';
import '../models/plan_addon.dart';
import '../models/subscription_plan.dart';
import '../services/plan_addon_gate.dart';

/// Before paying for an auction access plan: what it includes, and the add-ons (Approved Vehicles / Salvage Auction)
/// the user can tick for their price. Returns the ticked add-on codes, or null when closed without paying.
///
/// [queuedAfter]: the user's running auction plan ends then, so this plan starts after it; add-ons open today.
Future<List<String>?> showPlanAddonSheet(
  SubscriptionPlan plan, {
  Iterable<String> preselect = const [],
  DateTime? queuedAfter,
}) {
  return Get.bottomSheet<List<String>>(
    PlanAddonSheet(
      plan: plan,
      preselect: preselect.toSet(),
      queuedAfter: queuedAfter,
    ),
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
  );
}

class PlanAddonSheet extends StatefulWidget {
  final SubscriptionPlan plan;
  final Set<String> preselect;
  final DateTime? queuedAfter;

  const PlanAddonSheet({
    super.key,
    required this.plan,
    this.preselect = const {},
    this.queuedAfter,
  });

  @override
  State<PlanAddonSheet> createState() => _PlanAddonSheetState();
}

class _PlanAddonSheetState extends State<PlanAddonSheet> {
  late final Set<String> _picked = widget.plan.paidAddons
      .map((a) => a.addonCode)
      .where(widget.preselect.contains)
      .toSet();

  double get _total =>
      widget.plan.price +
      widget.plan.paidAddons
          .where((a) => _picked.contains(a.addonCode))
          .fold<double>(0, (s, a) => s + a.price);

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final plan = widget.plan;
    final rows = [
      for (final code in const [
        PlanAddonCode.approvedVehicles,
        PlanAddonCode.salvageAuction,
      ])
        if (plan.addon(code) != null &&
            (plan.addon(code)!.isIncluded || plan.addon(code)!.isPaid))
          plan.addon(code)!,
    ];
    final text = TextStyle(
      fontFamily: 'Montserrat',
      fontSize: 13.sp,
      color: AppColors.textPrimary,
    );
    return Container(
      padding: EdgeInsets.fromLTRB(
        20.w,
        12.h,
        20.w,
        16.h + MediaQuery.paddingOf(context).bottom,
      ),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(22.r)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40.w,
                height: 4.h,
                decoration: BoxDecoration(
                  color: AppColors.grey300,
                  borderRadius: BorderRadius.circular(4.r),
                ),
              ),
            ),
            SizedBox(height: 14.h),
            Text(
              l.addonSheetTitle,
              style: text.copyWith(
                fontSize: 16.sp,
                fontWeight: FontWeight.w700,
              ),
            ),
            SizedBox(height: 4.h),
            Text(
              l.addonSheetSubtitle,
              style: text.copyWith(fontSize: 12.sp, color: AppColors.grey600),
            ),
            SizedBox(height: 14.h),
            Row(
              children: [
                Expanded(
                  child: Text(
                    plan.name,
                    style: text.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
                Text(
                  formatRupees(plan.price),
                  style: text.copyWith(fontWeight: FontWeight.w600),
                ),
              ],
            ),
            Divider(height: 20.h),
            for (final a in rows)
              a.isIncluded
                  ? Padding(
                      padding: EdgeInsets.symmetric(vertical: 8.h),
                      child: Row(
                        children: [
                          Icon(
                            Icons.check_circle_rounded,
                            color: Colors.green.shade600,
                            size: 22.r,
                          ),
                          SizedBox(width: 10.w),
                          Expanded(
                            child: Text(addonName(a.addonCode), style: text),
                          ),
                          Text(
                            l.addonIncluded,
                            style: text.copyWith(
                              color: Colors.green.shade700,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    )
                  : InkWell(
                      key: Key('addonOption_${a.addonCode}'),
                      onTap: () => setState(() {
                        _picked.contains(a.addonCode)
                            ? _picked.remove(a.addonCode)
                            : _picked.add(a.addonCode);
                      }),
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 2.h),
                        child: Row(
                          children: [
                            Checkbox(
                              value: _picked.contains(a.addonCode),
                              activeColor: AppColors.primary,
                              visualDensity: VisualDensity.compact,
                              onChanged: (on) => setState(() {
                                on == true
                                    ? _picked.add(a.addonCode)
                                    : _picked.remove(a.addonCode);
                              }),
                            ),
                            Expanded(
                              child: Text(
                                l.addonAddModule(addonName(a.addonCode)),
                                style: text,
                              ),
                            ),
                            Text(
                              '+ ${formatRupees(a.price)}',
                              style: text.copyWith(fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                    ),
            SizedBox(height: 6.h),
            Text(
              l.addonEndsWithPlan,
              style: text.copyWith(fontSize: 11.sp, color: AppColors.grey600),
            ),
            if (widget.queuedAfter != null) ...[
              SizedBox(height: 4.h),
              Text(
                l.addonQueuedNote(
                  DateFormat('d MMM yyyy').format(widget.queuedAfter!),
                ),
                key: const Key('addonQueuedNote'),
                style: text.copyWith(
                  fontSize: 11.sp,
                  color: const Color(0xFF2E7D32),
                ),
              ),
            ],
            Divider(height: 22.h),
            Row(
              children: [
                Expanded(
                  child: Text(
                    l.addonTotal,
                    style: text.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                Text(
                  formatRupees(_total),
                  key: const Key('addonTotal'),
                  style: text.copyWith(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
            SizedBox(height: 14.h),
            KeyedSubtree(
              key: const Key('addonPayButton'),
              child: GradientButton.filled(
                text: l.addonPay(formatRupees(_total)),
                width: double.infinity,
                height: 48.h,
                onPressed: () => Get.back(result: _picked.toList()),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
