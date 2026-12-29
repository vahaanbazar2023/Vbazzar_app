import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../core/services/share_service.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/design_system/molecules/custom_snackbar.dart';
import '../../../core/design_system/templates/app_layout.dart';
import '../../../core/design_system/tokens/app_spacing.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../app_tour/screen_tour.dart';
import '../controllers/vehicle_listing_controller.dart';
import '../models/auction_listing.dart';
import '../models/vehicle_listing.dart';
import '../widgets/auction_detail_blocks.dart';
import 'gate_pass_sheet.dart';
import '../services/bid_flow.dart';
import '../../vehicle_reports/vehicle_report_flow.dart';
import '../../vehicle_reports/widgets/get_vehicle_report_box.dart';

class AuctionVehicleDetailScreen extends StatelessWidget {
  const AuctionVehicleDetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final args = Get.arguments as Map<String, dynamic>? ?? {};
    final vehicle = args['vehicle'] as VehicleListing?;

    if (vehicle == null) {
      return AppLayout(
        title: context.l10n.placeBidTitle,
        showBack: true,
        body: Center(child: Text(context.l10n.aucVehicleNotFound)),
      );
    }

    final VehicleListing v = vehicle;
    final String endAt = args['endAt'] as String? ?? '';
    // Ensure controller is available — create standalone instance if not registered via binding
    final ctrl = Get.isRegistered<VehicleListingController>()
        ? Get.find<VehicleListingController>()
        : Get.put(
            VehicleListingController(
              auctionType: 'live_auctions',
              vehicleType: v.vehicleType.toLowerCase(),
              auctionTitle: '',
            ),
            tag: v.vehicleId,
          );

    debugPrint(
      '🎯 [BidDetail] ctrl=${ctrl.runtimeType}, vehicleId=${v.vehicleId}',
    );

    return AppLayout(
      title: context.l10n.placeBidTitle,
      subtitle: '${context.l10n.auction_id}: ${v.auctionId}',
      showBack: true,
      body: TourScope(
        tourId: 'auction_detail',
        spots: (context) => [
          TourSpot(
            'aucDetailImages',
            context.l10n.tourAucDetailImagesTitle,
            context.l10n.tourAucDetailImagesBody,
            padding: 4,
          ),
          TourSpot(
            'aucDetailTimer',
            context.l10n.tourAucDetailTimerTitle,
            context.l10n.tourAucDetailTimerBody,
            padding: 4,
          ),
          TourSpot(
            'aucDetailBidInfo',
            context.l10n.tourAucDetailBidInfoTitle,
            context.l10n.tourAucDetailBidInfoBody,
            padding: 4,
          ),
          TourSpot(
            'aucDetailAccordion',
            context.l10n.tourAucDetailAccordionTitle,
            context.l10n.tourAucDetailAccordionBody,
            padding: 4,
          ),
          TourSpot(
            'aucDetailBid',
            context.l10n.tourAucDetailBidTitle,
            context.l10n.tourAucDetailBidBody,
            padding: 6,
          ),
        ],
        child: Column(
          children: [
            // ── Scrollable content ──────────────────────────────
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.sm,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DetailPhotoHeader(
                      images: v.images,
                      endAt: endAt,
                      title: '${v.make} | ${v.model}',
                      onShare: () async {
                        if (!Get.isRegistered<ShareService>()) return;
                        await ShareService.to.shareAuctionVehicle(
                          vehicleId: v.vehicleId,
                          name: '${v.make} ${v.model}'.trim(),
                          auctionId: v.auctionId,
                        );
                      },
                    ),

                    // ── 2×2 Info boxes ────────────────────────
                    Padding(
                      padding: const EdgeInsets.only(left: 8.0, right: 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: DetailInfoBox(
                              icon: Icons.gavel_rounded,
                              label: context.l10n.auction_id,
                              value: v.auctionId,
                            ),
                          ),
                          SizedBox(width: 8.w),
                          Expanded(
                            child: DetailInfoBox(
                              icon: Icons.description_outlined,
                              label: context.l10n.vehicleRef,
                              value: v.sellerReference.isNotEmpty
                                  ? v.sellerReference
                                  : v.vehicleId,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: 8.h),
                    Padding(
                      padding: const EdgeInsets.only(left: 8.0, right: 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: DetailInfoBox(
                              icon: Icons.app_registration_outlined,
                              label: context.l10n.registrationRto,
                              value: v.registeredRto.isNotEmpty
                                  ? v.registeredRto
                                  : context.l10n.na,
                            ),
                          ),
                          SizedBox(width: 8.w),
                          Expanded(
                            child: DetailInfoBox(
                              icon: Icons.badge_outlined,
                              label: context.l10n.regNumber,
                              value: v.registrationNo.isNotEmpty
                                  ? v.registrationNo
                                  : context.l10n.na,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: AppSpacing.md),

                    // ── Bid info — reactive: updates after each bid ───────
                    Obx(() {
                      // Find the freshest version of this vehicle from the
                      // controller's list; fall back to the initial snapshot.
                      final live =
                          ctrl.vehicles.firstWhereOrNull(
                            (x) => x.vehicleId == v.vehicleId,
                          ) ??
                          v;
                      return TourAnchor(
                        id: 'aucDetailBidInfo',
                        child: DetailSectionCard(
                          children: [
                            BidInfoRow(
                              label: context.l10n.your_bid,
                              value: '₹ ${_formatPrice(live.yourBid)}',
                            ),
                            BidInfoRow(
                              label: context.l10n.bids_left,
                              value: live.bidsLeft.toString().padLeft(2, '0'),
                            ),
                            BidInfoRow(
                              label: context.l10n.bids_received,
                              value: live.bidsReceived.toString().padLeft(
                                2,
                                '0',
                              ),
                            ),
                            BidInfoRow(
                              label: context.l10n.availableBuyingLimit,
                              value: '₹ ${_formatPrice(live.availableBalance)}',
                              isLast: true,
                            ),
                          ],
                        ),
                      );
                    }),
                    SizedBox(height: AppSpacing.md),

                    // ── Gate Pass (small) ─────────────────────
                    Align(
                      alignment: Alignment.centerRight,
                      child: GatePassButton(vehicle: v),
                    ),

                    SizedBox(height: AppSpacing.sm),

                    // ── Get RC / challan / valuation ──────────
                    GetVehicleReportBox(
                      vehicleNumber: v.registrationNo,
                      source: VehicleReportSource.auction,
                      sourceRef: v.vehicleId,
                      margin: EdgeInsets.only(bottom: AppSpacing.sm),
                    ),

                    // ── Vehicle Details accordion ─────────────
                    TourAnchor(
                      id: 'aucDetailAccordion',
                      child: _VehicleDetailsAccordion(v: v),
                    ),

                    SizedBox(height: 16.h),
                  ],
                ),
              ),
            ),

            // ── Fixed bottom: price + bid button ───────────────
            Obx(() {
              final live =
                  ctrl.vehicles.firstWhereOrNull(
                    (x) => x.vehicleId == v.vehicleId,
                  ) ??
                  v;
              return DetailBidBar(
                label: context.l10n.bidStartPrice,
                amount: '₹ ${_formatPrice(live.minimumPrice)}',
                buttonText: context.l10n.bid_now,
                isLoading: ctrl.isPlacingBid.value,
                onPressed: ctrl.isPlacingBid.value
                    ? null
                    : () => _showBidDialog(context, live, ctrl),
              );
            }),
          ],
        ),
      ),
    );
  }

  static String _formatPrice(int price) {
    if (price == 0) return '0';
    final s = price.toString();
    final buf = StringBuffer();
    int count = 0;
    for (int i = s.length - 1; i >= 0; i--) {
      if (count > 0 && count % 3 == 0) buf.write(',');
      buf.write(s[i]);
      count++;
    }
    return buf.toString().split('').reversed.join('');
  }

  static void _showBidDialog(
    BuildContext context,
    VehicleListing v,
    VehicleListingController ctrl,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => BidAmountSheet(
        subtitle: '${v.make} ${v.model} · ${v.registrationNo}',
        minimumBid: v.minimumPrice,
        bidsLeft: v.bidsLeft,
        bidsReceived: v.bidsReceived,
        validate: (amount) =>
            amount % 100 != 0 ? appL10n.bidMultipleOf100 : null,
        onSubmit: (amount) async {
          final error = await ctrl.placeBid(vehicle: v, bidAmount: amount);
          if (error == BidFlow.cancelled) return (error: null, close: false);
          // Gone to the subscription screen: just close the sheet.
          if (error == '__navigated__') return (error: null, close: true);
          if (error != null) return (error: error, close: false);
          CustomSnackbar.show(
            message: appL10n.bidPlacedSuccessfully,
            type: SnackbarType.success,
          );
          return (error: null, close: true);
        },
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Vehicle details accordion
// ─────────────────────────────────────────────────────────────────────────────

class _VehicleDetailsAccordion extends StatelessWidget {
  final VehicleListing v;
  const _VehicleDetailsAccordion({required this.v});

  @override
  Widget build(BuildContext context) {
    return DetailAccordion(
      title: context.l10n.vehicleDetailsTitle,
      children: [
        DetailRow(
          icon: Icons.calendar_today_outlined,
          label: context.l10n.repoDate,
          value: v.repoDate.isNotEmpty ? v.repoDate : context.l10n.na,
        ),
        DetailRow(
          icon: Icons.receipt_long_outlined,
          label: context.l10n.transactionFees,
          value: context.l10n.na,
        ),
        DetailRow(
          icon: Icons.directions_car_outlined,
          label: context.l10n.makeAndModel,
          value: '${v.make} ${v.model}',
        ),
        DetailRow(
          icon: Icons.build_circle_outlined,
          label: context.l10n.variant,
          value: v.variant.isNotEmpty ? v.variant : context.l10n.na,
        ),
        DetailRow(
          icon: Icons.date_range_outlined,
          label: context.l10n.mfgYear,
          value: v.year > 0 ? v.year.toString() : context.l10n.na,
        ),
        DetailRow(
          icon: Icons.color_lens_outlined,
          label: context.l10n.colour,
          value: v.colour.isNotEmpty ? v.colour : context.l10n.na,
        ),
        DetailRow(
          icon: Icons.speed_outlined,
          label: context.l10n.kilometers,
          value: v.kilometers > 0
              ? '${v.kilometers} ${context.l10n.km}'
              : context.l10n.na,
        ),
        DetailRow(
          icon: Icons.local_gas_station_outlined,
          label: context.l10n.fuelType,
          value: v.fuelType.isNotEmpty ? v.fuelType : context.l10n.na,
        ),
        DetailRow(
          icon: Icons.settings_outlined,
          label: context.l10n.transmission,
          value: v.transmission.isNotEmpty
              ? v.transmission
              : context.l10n.na,
        ),
        DetailRow(
          icon: Icons.person_outline_rounded,
          label: context.l10n.owner,
          value: v.owner.isNotEmpty ? v.owner : context.l10n.na,
        ),
        if (v.displayBankName.isNotEmpty)
          DetailRow(
            icon: Icons.account_balance_outlined,
            label: context.l10n.aucBankName,
            value: v.displayBankName,
          ),
        DetailRow(
          icon: Icons.confirmation_number_outlined,
          label: context.l10n.chassisNumber,
          value: v.chassisNo.isNotEmpty ? v.chassisNo : context.l10n.na,
        ),
        DetailRow(
          icon: Icons.memory_outlined,
          label: context.l10n.engineNumber,
          value: v.engineNo.isNotEmpty ? v.engineNo : context.l10n.na,
        ),
        DetailRow(
          icon: Icons.verified_outlined,
          label: context.l10n.rcStatus,
          value: context.l10n.na,
        ),
        DetailRow(
          icon: Icons.local_parking_outlined,
          label: context.l10n.parkingCharges,
          value: context.l10n.na,
        ),
        DetailRow(
          icon: Icons.warehouse_outlined,
          label: context.l10n.yard_name,
          value: v.yardName.isNotEmpty ? v.yardName : context.l10n.na,
        ),
        DetailRow(
          icon: Icons.location_city_outlined,
          label: context.l10n.yardDetails,
          value: v.yardLocation.isNotEmpty
              ? v.yardLocation
              : context.l10n.na,
        ),
        DetailRow(
          icon: Icons.notes_outlined,
          label: context.l10n.remarks,
          value: v.remarks.isNotEmpty ? v.remarks : context.l10n.na,
        ),
        DetailSubHeader(
          icon: Icons.contact_phone_outlined,
          title: context.l10n.contactDetails,
        ),
        DetailRow(
          icon: Icons.person_rounded,
          label: context.l10n.contactName,
          value: v.contactPersonName.isNotEmpty
              ? v.contactPersonName
              : context.l10n.na,
        ),
        DetailRow(
          icon: Icons.phone_outlined,
          label: context.l10n.mobileNo,
          value: v.contactPersonNumber.isNotEmpty
              ? v.contactPersonNumber
              : context.l10n.na,
          isLast: true,
        ),
      ],
    );
  }
}
