import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../core/design_system/design_system.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../auction/widgets/auto_bid.dart';
import '../../auction/widgets/bid_confirm_dialog.dart';
import '../models/salvage_models.dart';

/// Explains auto-bid before it is switched on, like the live-auction one (salvage has no per-vehicle limit to set).
class SalvageAutoBidDialog extends StatelessWidget {
  final SalvageVehicle vehicle;
  const SalvageAutoBidDialog({super.key, required this.vehicle});

  static Future<bool> show(BuildContext context, SalvageVehicle vehicle) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => SalvageAutoBidDialog(vehicle: vehicle),
    );
    return ok ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final v = vehicle;
    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 24.h),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20.r)),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AutoBidDialogHeader(
                title: l.aucAutoBidConfirmTitle,
                vehicleTitle: v.name,
                registrationNo: v.registrationNo,
                editing: false,
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(20.w, 18.h, 20.w, 20.h),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AutoBidHowItWorks(
                      text: l.aucAutoBidConfirmBody(
                        BidConfirmDialog.formatIndian(v.bidStep),
                        '${v.maxBids}',
                      ),
                    ),
                    SizedBox(height: 18.h),
                    Row(
                      children: [
                        Expanded(
                          child: GradientButton.outlined(
                            text: l.cancel,
                            width: double.infinity,
                            height: 38.h,
                            fontSize: 14.sp,
                            fontWeight: FontWeight.w600,
                            onPressed: () => Navigator.of(context).pop(false),
                          ),
                        ),
                        SizedBox(width: 12.w),
                        Expanded(
                          child: GradientButton.filled(
                            text: l.aucAutoBidConfirmCta,
                            width: double.infinity,
                            height: 38.h,
                            fontSize: 14.sp,
                            fontWeight: FontWeight.w700,
                            onPressed: () => Navigator.of(context).pop(true),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
