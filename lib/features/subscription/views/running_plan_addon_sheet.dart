import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/extensions/context_extensions.dart';
import '../models/plan_addon.dart';
import '../services/plan_addon_gate.dart';

/// What the user chose in [RunningPlanAddonSheet]: pay for [addons] on the running plan, or [renew] the plan instead.
class RunningPlanAddonChoice {
  final List<String> addons;
  final bool renew;

  const RunningPlanAddonChoice.addons(this.addons) : renew = false;
  const RunningPlanAddonChoice.renew() : addons = const [], renew = true;
}

/// The user already has [plan] running: shows each add-on's state on it and lets them pay for just the add-ons they
/// tick (they open now and end with the plan). With [offerRenew], a link to buy the plan again instead.
/// Returns null when closed without choosing.
Future<RunningPlanAddonChoice?> showRunningPlanAddonSheet(
  RunningAuctionPlan plan, {
  Iterable<String> preselect = const [],
  bool offerRenew = false,
}) {
  return Get.bottomSheet<RunningPlanAddonChoice>(
    RunningPlanAddonSheet(
      plan: plan,
      preselect: preselect.toSet(),
      offerRenew: offerRenew,
    ),
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
  );
}

class RunningPlanAddonSheet extends StatefulWidget {
  final RunningAuctionPlan plan;
  final Set<String> preselect;
  final bool offerRenew;

  const RunningPlanAddonSheet({
    super.key,
    required this.plan,
    this.preselect = const {},
    this.offerRenew = false,
  });

  @override
  State<RunningPlanAddonSheet> createState() => _RunningPlanAddonSheetState();
}

class _RunningPlanAddonSheetState extends State<RunningPlanAddonSheet> {
  late final Set<String> _picked = () {
    final buyable = widget.plan.buyable.map((a) => a.addonCode).toSet();
    final wanted = buyable.intersection(widget.preselect);
    // Nothing asked for: tick everything there is to buy (usually just one).
    return wanted.isNotEmpty ? wanted : buyable;
  }();

  double get _total => widget.plan.buyable
      .where((a) => _picked.contains(a.addonCode))
      .fold<double>(0, (s, a) => s + (a.price ?? 0));

  String _date(DateTime? d) => d == null ? '' : DateFormat('d MMM yyyy').format(d);

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final plan = widget.plan;
    final text = TextStyle(
      fontFamily: 'Montserrat',
      fontSize: 13.sp,
      color: AppColors.textPrimary,
    );
    final rows = [
      for (final code in const [
        PlanAddonCode.approvedVehicles,
        PlanAddonCode.salvageAuction,
      ])
        if (plan.addon(code) != null) plan.addon(code)!,
    ];

    Widget status(UserPlanAddon a, String label, {Color? color, IconData? icon}) => Padding(
      key: Key('runningAddon_${a.addonCode}_${a.state}'),
      padding: EdgeInsets.symmetric(vertical: 9.h),
      child: Row(
        children: [
          Icon(
            icon ?? Icons.check_circle_rounded,
            color: color ?? Colors.green.shade600,
            size: 22.r,
          ),
          SizedBox(width: 10.w),
          Expanded(child: Text(addonName(a.addonCode), style: text)),
          Flexible(
            child: Text(
              label,
              textAlign: TextAlign.end,
              style: text.copyWith(
                fontSize: 12.sp,
                color: color ?? Colors.green.shade700,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );

    Widget row(UserPlanAddon a) {
      if (a.state == 'included') return status(a, l.addonIncluded);
      if (a.state == 'active') {
        return status(a, l.addonStateActiveUntil(_date(a.endsAt ?? plan.endDate)));
      }
      if (a.isCovered) return status(a, l.addonStateCovered);
      if (a.isPending) {
        return status(
          a,
          l.addonStatePending,
          color: Colors.orange.shade800,
          icon: Icons.hourglass_top_rounded,
        );
      }
      if (!a.canBuy) {
        return status(
          a,
          l.addonStateNotOffered,
          color: AppColors.grey500,
          icon: Icons.remove_circle_outline_rounded,
        );
      }
      return InkWell(
        key: Key('runningAddonOption_${a.addonCode}'),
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
                  on == true ? _picked.add(a.addonCode) : _picked.remove(a.addonCode);
                }),
              ),
              Expanded(
                child: Text(l.addonAddModule(addonName(a.addonCode)), style: text),
              ),
              Text(
                formatRupees(a.price ?? 0),
                style: text.copyWith(fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      );
    }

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
              l.addonOnlyTitle(plan.planName),
              key: const Key('runningAddonTitle'),
              style: text.copyWith(fontSize: 16.sp, fontWeight: FontWeight.w700),
            ),
            SizedBox(height: 4.h),
            Text(
              plan.endDate == null
                  ? l.addonEndsWithPlan
                  : l.addonOnlySubtitle(_date(plan.endDate)),
              style: text.copyWith(fontSize: 12.sp, color: AppColors.grey600),
            ),
            Divider(height: 22.h),
            for (final a in rows) row(a),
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
                  key: const Key('runningAddonTotal'),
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
              key: const Key('runningAddonPayButton'),
              child: GradientButton.filled(
                text: l.addonPay(formatRupees(_total)),
                width: double.infinity,
                height: 48.h,
                onPressed: _picked.isEmpty
                    ? null
                    : () => Get.back(
                        result: RunningPlanAddonChoice.addons(_picked.toList()),
                      ),
              ),
            ),
            if (widget.offerRenew) ...[
              SizedBox(height: 6.h),
              Center(
                child: TextButton(
                  key: const Key('runningAddonRenew'),
                  onPressed: () => Get.back(result: const RunningPlanAddonChoice.renew()),
                  child: Text(
                    l.addonOnlyRenewInstead(plan.planName),
                    style: text.copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
