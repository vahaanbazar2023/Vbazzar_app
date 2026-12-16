import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/localisation/app_localizations.dart';
import '../../subscription/models/plan_addon.dart';
import '../../subscription/services/plan_addon_gate.dart';

/// ₹1,25,000 (Indian grouping), "—" for none.
String salvageRupees(num? amount) =>
    amount == null ? '—' : formatRupees(amount);

String salvageDate(DateTime? t) =>
    t == null ? '—' : DateFormat('d MMM yyyy, h:mm a').format(t);

String salvageLossLabel(AppLocalizations l, String lossType) {
  switch (lossType) {
    case 'accident':
      return l.salvLossAccident;
    case 'flood':
      return l.salvLossFlood;
    case 'fire':
      return l.salvLossFire;
    case 'theft_recovery':
      return l.salvLossTheft;
    case 'other':
      return l.salvLossOther;
    default:
      return lossType;
  }
}

String salvageRcLabel(AppLocalizations l, String rc) {
  switch (rc) {
    case 'active':
      return l.salvRcActive;
    case 'cancelled':
      return l.salvRcCancelled;
    case 'to_be_cancelled':
      return l.salvRcToBeCancelled;
    default:
      return rc;
  }
}

String salvageYesNo(AppLocalizations l, bool? v) =>
    v == null ? '—' : (v ? l.yes : l.no);

/// "Ends in 02:14:09" / "Starts in ..." / "Ended", ticking every second.
class SalvageCountdown extends StatefulWidget {
  final DateTime? startAt;
  final DateTime? endAt;
  final TextStyle? style;

  const SalvageCountdown({super.key, this.startAt, this.endAt, this.style});

  @override
  State<SalvageCountdown> createState() => _SalvageCountdownState();
}

class _SalvageCountdownState extends State<SalvageCountdown> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String _fmt(Duration d) {
    if (d.inDays > 0)
      return '${d.inDays}d ${d.inHours % 24}h ${d.inMinutes % 60}m';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.inHours)}:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}';
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final now = DateTime.now();
    final String text;
    if (widget.startAt != null && now.isBefore(widget.startAt!)) {
      text = l.salvStartsIn(_fmt(widget.startAt!.difference(now)));
    } else if (widget.endAt != null && now.isBefore(widget.endAt!)) {
      text = l.salvEndsIn(_fmt(widget.endAt!.difference(now)));
    } else {
      text = l.salvEnded;
    }
    return Text(
      text,
      style:
          widget.style ??
          TextStyle(
            fontFamily: 'Montserrat',
            fontSize: 11.sp,
            fontWeight: FontWeight.w600,
            color: AppColors.primary,
          ),
    );
  }
}

class SalvageChip extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;

  const SalvageChip({
    super.key,
    required this.label,
    required this.color,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20.r),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 11.r, color: color),
            SizedBox(width: 3.w),
          ],
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Montserrat',
              fontSize: 10.sp,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// Empty list / error / salvage locked, centred with an optional action.
class SalvageMessage extends StatelessWidget {
  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const SalvageMessage({
    super.key,
    required this.icon,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  /// Shown when the server answers SALVAGE_ACCESS_REQUIRED (the add-on ended or was revoked).
  factory SalvageMessage.locked(
    BuildContext context, {
    VoidCallback? onUnlocked,
  }) {
    return SalvageMessage(
      icon: Icons.lock_rounded,
      message: context.l10n.addonLockedTitle(context.l10n.salvageAuction),
      actionLabel: context.l10n.addonUnlock,
      onAction: () async {
        if (await ensureModuleAccess(PlanAddonCode.salvageAuction))
          onUnlocked?.call();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(24.r),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 44.r, color: AppColors.grey400),
            SizedBox(height: 12.h),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 13.sp,
                color: AppColors.grey600,
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              SizedBox(height: 16.h),
              GradientButton.filled(
                text: actionLabel!,
                width: 200.w,
                height: 42.h,
                onPressed: onAction,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Label / value row for the vehicle details.
class SalvageFact extends StatelessWidget {
  final String label;
  final String value;

  const SalvageFact(this.label, this.value, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 5.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130.w,
            child: Text(
              label,
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 12.sp,
                color: AppColors.grey600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value.isEmpty ? '—' : value,
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 12.sp,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class SalvageSection extends StatelessWidget {
  final String title;
  final List<Widget> children;

  const SalvageSection({
    super.key,
    required this.title,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: EdgeInsets.only(bottom: 12.h),
      padding: EdgeInsets.fromLTRB(14.w, 12.h, 14.w, 8.h),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: AppColors.grey200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontFamily: 'Montserrat',
              fontSize: 14.sp,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          SizedBox(height: 6.h),
          ...children,
        ],
      ),
    );
  }
}
