import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/services/share_service.dart';
import '../../../core/localisation/app_localizations.dart';
import '../../subscription/models/plan_addon.dart';
import '../../subscription/services/plan_addon_gate.dart';
import '../../auction/widgets/vehicle_bid_card.dart' show DetailPair;
import '../../vehicle_reports/vehicle_report_flow.dart';
import '../../vehicle_reports/widgets/get_vehicle_report_box.dart';
import '../models/salvage_models.dart';
import '../services/salvage_feed.dart';

/// ₹1,25,000 (Indian grouping), "—" for none.
String salvageRupees(num? amount) =>
    amount == null ? '—' : formatRupees(amount);

String salvageDay(DateTime? t) =>
    t == null ? '' : DateFormat('d MMM yyyy').format(t);

String salvageLossLabel(AppLocalizations l, String lossType) {
  switch (lossType) {
    case 'total_loss':
      return l.salvLossTotal;
    case 'partial_loss':
      return l.salvLossPartial;
    case 'flood':
      return l.salvLossFlood;
    case 'fire':
      return l.salvLossFire;
    case 'theft_recovered':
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

/// What a card shows under "See more" / "Details". Blank pairs are skipped by the cards.
List<DetailPair> salvageDetailPairs(
  AppLocalizations l,
  SalvageVehicle v, {
  bool prices = false,
}) => [
  (
    l.salvLossType,
    salvageLossLabel(l, v.lossType),
    l.salvAccidentDate,
    salvageDay(v.accidentDate),
  ),
  (
    l.salvRcStatus,
    salvageRcLabel(l, v.rcStatus),
    l.salvCertificate,
    salvageYesNo(l, v.salvageCertificateAvailable),
  ),
  (
    l.salvDrivable,
    salvageYesNo(l, v.isDrivable),
    l.salvClaimNumber,
    v.claimNumber,
  ),
  (l.chassis_no, v.chassisNo, l.engine_no, v.engineNo),
  (l.registered_rto, v.registeredRto, l.transmission, v.transmission),
  (l.variant, v.variant, l.colour, v.colour),
  (l.fuel_type, v.fuelType, l.owner, v.owner),
  (
    l.salvKms,
    v.kilometers == null ? '' : formatIndianNumber(v.kilometers!),
    l.market_value,
    v.marketValue == null ? '' : salvageRupees(v.marketValue),
  ),
  if (prices)
    (l.start_price, salvageRupees(v.startPrice), l.salvInsurer, v.insurerName),
  (l.aucContactPerson, v.contactPersonName, l.aucMobile, v.contactPersonNumber),
  (l.parking_charges, v.parkingCharges, '', ''),
  (l.yard_name, v.yardName, l.yard_location, v.yardFullLocation),
];

String formatIndianNumber(num n) =>
    NumberFormat.decimalPattern('en_IN').format(n);

/// Damage first, then the remarks: a card has one free-text line.
String salvageRemarks(SalvageVehicle v) =>
    [v.damageDescription, v.remarks].where((e) => e.isNotEmpty).join('\n');

/// Why no bid can be placed on an auction that is not upcoming, or null when bidding is open.
String? salvageClosedLabel(AppLocalizations l, SalvageVehicle v) =>
    v.canBid ? null : (v.isLive ? l.salvNoBidsLeft : l.salvBiddingClosed);

/// Shares the vehicle like a live-auction one (same link type; the app opens SVH ids on the salvage page).
Future<void> shareSalvageVehicle(SalvageVehicle v) async {
  if (!Get.isRegistered<ShareService>()) return;
  await ShareService.to.shareAuctionVehicle(
    vehicleId: v.vehicleId,
    name: v.name,
    auctionId: v.auctionId,
  );
}

/// Get RC / challan / valuation strip.
Widget salvageReportBox(SalvageVehicle v, {EdgeInsetsGeometry? margin}) =>
    GetVehicleReportBox(
      vehicleNumber: v.registrationNo,
      source: VehicleReportSource.other,
      sourceRef: v.vehicleId,
      compact: true,
      margin: margin,
    );

/// A [SalvageFeed] on screen: skeleton, locked / error / empty message, or the list with pull to refresh and load more.
class SalvageFeedView<T> extends StatelessWidget {
  final SalvageFeed<T> feed;
  final Widget skeleton;
  final IconData emptyIcon;
  final String emptyMessage;
  final EdgeInsets padding;
  final double spacing;
  final Widget Function(T item) itemBuilder;

  const SalvageFeedView({
    super.key,
    required this.feed,
    required this.skeleton,
    required this.emptyIcon,
    required this.emptyMessage,
    required this.padding,
    required this.spacing,
    required this.itemBuilder,
  });

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: feed,
    builder: (context, _) {
      if (feed.loading) return skeleton;
      final err = feed.error;
      if (err is SalvageApiException && err.isAccessRequired) {
        return SalvageMessage.locked(context, onUnlocked: feed.load);
      }
      if (err != null) {
        return SalvageMessage(
          icon: Icons.error_outline,
          message: err is SalvageApiException
              ? err.message
              : context.l10n.salvLoadFailed,
          actionLabel: context.l10n.retry,
          onAction: feed.load,
        );
      }
      final items = feed.items;
      return RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () => feed.load(silent: true),
        child: items.isEmpty
            ? LayoutBuilder(
                builder: (context, box) => SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  child: SizedBox(
                    height: box.maxHeight,
                    child: SalvageMessage(
                      icon: emptyIcon,
                      message: emptyMessage,
                    ),
                  ),
                ),
              )
            : NotificationListener<ScrollNotification>(
                onNotification: (n) {
                  if (n.metrics.axis == Axis.vertical &&
                      n.metrics.pixels > n.metrics.maxScrollExtent - 300) {
                    feed.loadMore();
                  }
                  return false;
                },
                child: ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: padding,
                  itemCount: items.length + (feed.loadingMore ? 1 : 0),
                  itemBuilder: (context, i) => i >= items.length
                      ? Padding(
                          padding: EdgeInsets.symmetric(vertical: 8.h),
                          child: const Center(
                            child: CircularProgressIndicator(
                              color: AppColors.primary,
                            ),
                          ),
                        )
                      : Padding(
                          key: ValueKey(feed.idOf(items[i])),
                          padding: EdgeInsets.only(bottom: spacing),
                          child: itemBuilder(items[i]),
                        ),
                ),
              ),
      );
    },
  );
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
        padding: EdgeInsets.all(32.r),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80.r,
              height: 80.r,
              decoration: BoxDecoration(
                color: AppColors.grey50,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.grey200),
              ),
              child: Icon(icon, color: AppColors.grey400, size: 38.r),
            ),
            SizedBox(height: 16.h),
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
