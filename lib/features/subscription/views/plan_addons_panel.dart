import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/extensions/context_extensions.dart';
import '../models/plan_addon.dart';
import '../services/plan_addon_gate.dart';
import 'running_plan_addon_sheet.dart';

/// On a running auction plan card (My Plans): each add-on's state on that plan, and "Buy add-ons" when some can be
/// bought — the user pays only for the add-ons, not for the plan again.
class PlanAddonsPanel extends StatefulWidget {
  final String userSubCode;

  /// For tests: replaces the /plan-addons/my call.
  final Future<MyPlanAddons?> Function()? load;

  const PlanAddonsPanel({super.key, required this.userSubCode, this.load});

  /// One /plan-addons/my call shared by every card on the screen (refreshed after a purchase).
  static Future<MyPlanAddons?>? _shared;
  static DateTime? _sharedAt;

  static Future<MyPlanAddons?> _fetchShared() {
    final fresh =
        _sharedAt != null &&
        DateTime.now().difference(_sharedAt!) < const Duration(seconds: 30);
    if (_shared == null || !fresh) {
      _sharedAt = DateTime.now();
      _shared = fetchMyPlanAddons();
    }
    return _shared!;
  }

  static void invalidate() {
    _shared = null;
    _sharedAt = null;
  }

  @override
  State<PlanAddonsPanel> createState() => _PlanAddonsPanelState();
}

class _PlanAddonsPanelState extends State<PlanAddonsPanel> {
  late Future<MyPlanAddons?> _future = _load();
  bool _busy = false;

  Future<MyPlanAddons?> _load() =>
      widget.load?.call() ?? PlanAddonsPanel._fetchShared();

  Future<void> _buy(RunningAuctionPlan plan) async {
    final choice = await showRunningPlanAddonSheet(plan);
    if (choice == null || choice.addons.isEmpty) return;
    setState(() => _busy = true);
    final ok = await buyAddonsOnPlan(plan, choice.addons);
    if (!mounted) return;
    if (ok) PlanAddonsPanel.invalidate();
    setState(() {
      _busy = false;
      if (ok) _future = _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<MyPlanAddons?>(
      future: _future,
      builder: (context, snap) {
        RunningAuctionPlan? plan;
        for (final p in snap.data?.plans ?? const <RunningAuctionPlan>[]) {
          if (p.userSubCode == widget.userSubCode) plan = p;
        }
        // Nothing to show: still loading, an older server, or a plan that offers no add-ons at all.
        if (plan == null ||
            plan.addons.every((a) => a.state == 'not_available')) {
          return const SizedBox.shrink();
        }
        final l = context.l10n;
        final style = TextStyle(
          fontFamily: 'Montserrat',
          fontSize: 12.sp,
          color: AppColors.black,
        );
        String label(UserPlanAddon a) => switch (a.state) {
          'included' => l.addonIncluded,
          'active' =>
            a.endsAt == null
                ? l.addonIncluded
                : l.addonStateActiveUntil(formatPlanAddonDate(a.endsAt!)),
          'covered' => l.addonStateCovered,
          'pending' => l.addonStatePending,
          'available' => formatRupees(a.price ?? 0),
          _ => l.addonStateNotOffered,
        };
        Color tint(UserPlanAddon a) => switch (a.state) {
          'included' || 'active' || 'covered' => const Color(0xFF2E7D32),
          'pending' => Colors.orange.shade800,
          'available' => AppColors.primary,
          _ => AppColors.grey500,
        };
        final current = plan;
        return Padding(
          key: Key('planAddonsPanel_${widget.userSubCode}'),
          padding: EdgeInsets.only(top: 12.h),
          child: Container(
            padding: EdgeInsets.fromLTRB(12.w, 10.h, 12.w, 10.h),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF8F6),
              borderRadius: BorderRadius.circular(12.r),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.addonsOnPlan,
                  style: style.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.grey600,
                  ),
                ),
                SizedBox(height: 6.h),
                for (final a in current.addons)
                  if (a.state != 'not_available')
                    Padding(
                      padding: EdgeInsets.symmetric(vertical: 3.h),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(addonName(a.addonCode), style: style),
                          ),
                          Text(
                            label(a),
                            key: Key('planAddonState_${a.addonCode}'),
                            style: style.copyWith(
                              fontWeight: FontWeight.w600,
                              color: tint(a),
                            ),
                          ),
                        ],
                      ),
                    ),
                if (current.buyable.isNotEmpty) ...[
                  SizedBox(height: 6.h),
                  SizedBox(
                    width: double.infinity,
                    height: 36.h,
                    child: OutlinedButton.icon(
                      key: const Key('planAddonsBuy'),
                      onPressed: _busy ? null : () => _buy(current),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primary,
                        side: const BorderSide(color: AppColors.primary),
                        minimumSize: Size(0, 36.h),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20.r),
                        ),
                      ),
                      icon: _busy
                          ? SizedBox(
                              width: 14.r,
                              height: 14.r,
                              child: const CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            )
                          : Icon(Icons.add_circle_outline_rounded, size: 16.r),
                      label: Text(
                        l.addonsBuy,
                        style: style.copyWith(
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

String formatPlanAddonDate(DateTime d) {
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  return '${d.day} ${months[d.month - 1]} ${d.year}';
}
