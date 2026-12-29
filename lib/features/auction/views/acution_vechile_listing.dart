import '../../../core/design_system/molecules/custom_snackbar.dart';
import '../../../core/services/share_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/design_system/templates/app_layout.dart';
import '../../../core/design_system/tokens/app_spacing.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../app_tour/screen_tour.dart';
import '../controllers/vehicle_listing_controller.dart';
import '../models/vehicle_listing.dart';
import 'auction_activity_fab.dart';
import 'gate_pass_sheet.dart';
import '../services/bid_flow.dart';
import '../../vehicle_reports/vehicle_report_flow.dart';
import '../../vehicle_reports/widgets/get_vehicle_report_box.dart';
import '../widgets/auction_filter_sheet.dart';
import '../widgets/auction_list_header.dart';
import '../widgets/vehicle_bid_card.dart';

export '../widgets/vehicle_bid_card.dart' show nextBidAfterUpdate;

class AuctionVehicleListingScreen extends GetView<VehicleListingController> {
  const AuctionVehicleListingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AuctionListingTour(
      child: AppLayout(
        title: controller.auctionTitle.isNotEmpty
            ? controller.auctionTitle
            : context.l10n.liveAuctions,
        showBack: true,
        // Listing screens have no bottom nav; the lists pad themselves instead.
        showBottomNav: false,
        headerExtra: AuctionListHeader(
          searchController: controller.searchController,
          hidden: controller.chromeHidden,
          tabController: controller.tabController,
          onFilter: () => AuctionFilterSheet.show(context, controller),
        ),
        body: Stack(
          fit: StackFit.expand,
          children: [
            NotificationListener<ScrollNotification>(
              onNotification: controller.onListScroll,
              child: TabBarView(
                controller: controller.tabController,
                children: List.generate(3, (i) => _TabContent(tabIndex: i)),
              ),
            ),
            Positioned(
              right: 16,
              bottom: MediaQuery.paddingOf(context).bottom + AppLayout.fabBottom,
              child: const AuctionActivityFab(),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Per-tab content
// ─────────────────────────────────────────────────────────────────────────────

class _TabContent extends StatelessWidget {
  final int tabIndex;
  const _TabContent({required this.tabIndex});

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<VehicleListingController>();
    return Obx(() {
      // Show search results if search is active
      if (ctrl.isSearchActive) {
        if (ctrl.isSearching.value) {
          return const VehicleBidCardSkeletonList();
        }
        final searchError = ctrl.searchError.value;
        if (searchError.isNotEmpty) {
          return Center(
            child: Padding(
              padding: EdgeInsets.all(AppSpacing.md),
              child: Text(
                searchError,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Montserrat',
                  fontSize: 14.sp,
                  color: AppColors.grey600,
                ),
              ),
            ),
          );
        }
        final searchVehicles = ctrl.searchResults;
        if (searchVehicles.isEmpty) {
          return Center(
            child: Text(
              context.l10n.aucNoVehiclesFoundShort,
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 12.sp,
                color: AppColors.grey500,
              ),
            ),
          );
        }
        return ListView.builder(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.s,
            AppSpacing.md,
            AppLayout.listBottomPadding(context),
          ),
          itemCount: searchVehicles.length,
          itemBuilder: (_, index) {
            return Padding(
              padding: EdgeInsets.only(bottom: AppSpacing.s),
              child: _VehicleCard(
                key: ValueKey('search-${searchVehicles[index].vehicleId}'),
                vehicle: searchVehicles[index],
                bidIncrementAmount: ctrl.bidIncrementAmount,
                controller: ctrl,
                isUpcoming: tabIndex == 2, // search is scoped to this tab
              ),
            );
          },
        );
      }

      // Show normal tab content
      if (ctrl.tabLoading(tabIndex).value) {
        return VehicleBidCardSkeletonList(isUpcoming: tabIndex == 2);
      }
      final error = ctrl.tabError(tabIndex).value;
      if (error.isNotEmpty) {
        return Center(
          child: Padding(
            padding: EdgeInsets.all(AppSpacing.md),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  error,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 14.sp,
                    color: AppColors.grey600,
                  ),
                ),
                SizedBox(height: AppSpacing.md),
                GradientButton.filled(
                  text: context.l10n.retry,
                  onPressed: ctrl.refresh,
                  width: 120.w,
                ),
              ],
            ),
          ),
        );
      }
      final vehicles = ctrl.tabVehicles(tabIndex);
      if (vehicles.isEmpty) {
        return Center(
          child: Text(
            context.l10n.noVehiclesFound,
            style: TextStyle(
              fontFamily: 'Montserrat',
              fontSize: 12.sp,
              color: AppColors.grey500,
            ),
          ),
        );
      }
      final loadingMore = ctrl.tabLoadingMore(tabIndex).value;
      return ListView.builder(
        controller: ctrl.scrollControllers[tabIndex],
        padding: EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.s,
          AppSpacing.md,
          AppLayout.listBottomPadding(context),
        ),
        itemCount: vehicles.length + (loadingMore ? 1 : 0),
        itemBuilder: (_, index) {
          if (index >= vehicles.length) {
            return Padding(
              padding: EdgeInsets.symmetric(vertical: 8.h),
              child: const Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              ),
            );
          }
          return Padding(
            padding: EdgeInsets.only(bottom: AppSpacing.s),
            child: TourAnchor(
              id: 'aucListCard',
              child: _VehicleCard(
                key: ValueKey(vehicles[index].vehicleId),
                vehicle: vehicles[index],
                bidIncrementAmount: ctrl.bidIncrementAmount,
                controller: ctrl,
                isUpcoming: tabIndex == 2,
              ),
            ),
          );
        },
      );
    });
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Vehicle Card — matching the screenshot design
// ─────────────────────────────────────────────────────────────────────────────

class _VehicleCard extends StatelessWidget {
  final VehicleListing vehicle;
  final int bidIncrementAmount;
  final VehicleListingController controller;
  final bool isUpcoming;

  const _VehicleCard({
    super.key,
    required this.vehicle,
    required this.bidIncrementAmount,
    required this.controller,
    this.isUpcoming = false,
  });

  @override
  Widget build(BuildContext context) {
    final v = vehicle;
    return VehicleBidCard(
      images: v.images,
      endAt: v.auctionEndDate,
      title: '${v.make} ${v.model}',
      subtitle: '${v.registrationNo}  ·  ${v.year}',
      sellerName: v.displayBankName,
      details: [
        (
          context.l10n.rc_availability,
          v.rcAvailability,
          context.l10n.repo_date,
          v.repoDate,
        ),
        (
          context.l10n.chassis_no,
          v.chassisNo,
          context.l10n.engine_no,
          v.engineNo,
        ),
        (
          context.l10n.registered_rto,
          v.registeredRto,
          context.l10n.transmission,
          v.transmission,
        ),
        (
          context.l10n.variant,
          v.variant,
          context.l10n.colour,
          v.colour,
        ),
        (
          context.l10n.fuel_type,
          v.fuelType,
          context.l10n.owner,
          v.owner,
        ),
        (
          context.l10n.aucContactPerson,
          v.contactPersonName,
          context.l10n.aucMobile,
          v.contactPersonNumber,
        ),
        (
          context.l10n.parking_charges,
          v.parkingCharges,
          context.l10n.transaction_fees,
          v.transactionFees,
        ),
        (
          context.l10n.yard_name,
          v.yardName,
          context.l10n.yard_location,
          v.yardLocation,
        ),
      ],
      remarks: v.remarks,
      availableBalance: v.availableBalance,
      yourBid: v.yourBid,
      isWinning:
          v.currentHighestBid == null || v.yourBid >= v.currentHighestBid!,
      currentHighestBid: v.currentHighestBid,
      minimumPrice: v.minimumPrice,
      // minimum_next_bid from the API is the correct next valid bid amount.
      minimumNextBid: v.minimumNextBid ?? v.minimumPrice,
      bidIncrement: (v.bidIncrementAmount ?? 0) > 0
          ? v.bidIncrementAmount!
          : bidIncrementAmount > 0
          ? bidIncrementAmount
          : 5000,
      bidsLeft: v.bidsLeft,
      bidsReceived: v.bidsReceived,
      isUpcoming: isUpcoming,
      isWishlisted: v.isWishlisted,
      isWatchlisted: v.isWatchlisted,
      onWishlist: () => controller.toggleWishlist(v),
      onWatchlist: () => controller.toggleWatchlist(v),
      onShare: () async {
        if (!Get.isRegistered<ShareService>()) return;
        await ShareService.to.shareAuctionVehicle(
          vehicleId: v.vehicleId,
          name: '${v.make} ${v.model}'.trim(),
          auctionId: v.auctionId,
        );
      },
      onPlaceBid: _placeBid,
      detailsFooter: GatePassButton(vehicle: v),
      // Get RC / challan / valuation for this vehicle (paid report).
      footer: GetVehicleReportBox(
        vehicleNumber: v.registrationNo,
        source: VehicleReportSource.auction,
        sourceRef: v.vehicleId,
        compact: true,
        margin: EdgeInsets.fromLTRB(10.w, 0, 10.w, 10.h),
      ),
    );
  }

  Future<void> _placeBid(int amount) async {
    final error = await controller.placeBid(
      vehicle: vehicle,
      bidAmount: amount,
    );
    if (error == BidFlow.cancelled) return;
    if (error != null && error != '__navigated__') {
      CustomSnackbar.show(message: error, type: SnackbarType.error);
    } else if (error == null) {
      CustomSnackbar.show(
        message: appL10n.bidPlacedSuccessfully,
        type: SnackbarType.success,
      );
    }
  }
}
