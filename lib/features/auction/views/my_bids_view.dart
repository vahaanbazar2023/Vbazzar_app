import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/design_system/molecules/custom_snackbar.dart';
import '../../../core/design_system/templates/app_layout.dart';
import '../../../core/design_system/tokens/app_spacing.dart';
import '../../../core/extensions/context_extensions.dart';
import '../controllers/my_bids_wins_controller.dart';
import '../models/my_bids_wins_models.dart';
import 'my_bid_detail_view.dart';
import '../services/bid_flow.dart';
import '../widgets/my_vehicle_card.dart';

class MyBidsView extends GetView<MyBidsController> {
  const MyBidsView({super.key});

  @override
  Widget build(BuildContext context) {
    return AppLayout(
      title: context.l10n.myBids,
      subtitle: context.l10n.yourAuctionBids,
      showBack: true,
      // Search: make, model, registration, vehicle ID or auction title.
      headerExtra: Padding(
        padding: EdgeInsets.fromLTRB(16.w, 4.h, 16.w, 4.h),
        child: CustomSearchBar(
          controller: controller.searchController,
          hint: context.l10n.aucSearchMyBids,
          showGradientBorder: false,
          borderColor: AppColors.grey300,
          height: 40,
        ),
      ),
      body: Obx(() {
        if (controller.isLoading.value) {
          return const MyVehicleCardSkeletonList();
        }
        if (controller.errorMessage.value != null) {
          return _ErrorState(
            message: controller.errorMessage.value!,
            onRetry: controller.refresh,
          );
        }
        final query = controller.searchQuery.value.trim();
        final visible = controller.visibleBids;
        if (visible.isEmpty && query.isNotEmpty) {
          return _EmptyState(
            icon: Icons.search_off_rounded,
            message: context.l10n.aucNoVehiclesFoundMatching(query),
          );
        }
        if (visible.isEmpty) {
          return _EmptyState(
            icon: Icons.gavel_outlined,
            message: context.l10n.noBidsYet,
          );
        }
        return RefreshIndicator(
          color: AppColors.primary,
          onRefresh: controller.refresh,
          child: ListView.builder(
            controller: controller.scrollController,
            padding: EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
            ),
            itemCount:
                visible.length + (controller.isLoadingMore.value ? 1 : 0),
            itemBuilder: (_, i) {
              if (i >= visible.length) {
                return Padding(
                  padding: EdgeInsets.symmetric(vertical: 16.h),
                  child: const Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  ),
                );
              }
              return Padding(
                padding: EdgeInsets.only(bottom: AppSpacing.md),
                child: _BidCard(
                  key: ValueKey(visible[i].bidId),
                  item: visible[i],
                ),
              );
            },
          ),
        );
      }),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Bid card — matches auction vehicle listing card layout
// ─────────────────────────────────────────────────────────────────────────────

class _BidCard extends StatelessWidget {
  final MyBidItem item;
  const _BidCard({super.key, required this.item});

  Future<void> _placeBid(int amount) async {
    final ctrl = Get.find<MyBidsController>();
    final error = await ctrl.placeBid(
      bidItem: item,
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

  Color get _statusColor {
    switch (item.bidStatus.toLowerCase()) {
      case 'approved':
        return AppColors.success;
      case 'rejected':
        return AppColors.error;
      case 'pending':
        return AppColors.warning;
      case 'won':
        return AppColors.success;
      case 'lost':
        return AppColors.error;
      default:
        return AppColors.grey600;
    }
  }

  String _statusLabel(BuildContext context) {
    switch (item.bidStatus.toLowerCase()) {
      case 'approved':
        return context.l10n.aucWinning;
      case 'rejected':
        return context.l10n.aucOutbid;
      case 'pending':
        return context.l10n.pendingStatus;
      case 'won':
        return context.l10n.aucStatusWon;
      case 'lost':
        return context.l10n.aucStatusLost;
      default:
        final s = item.bidStatus;
        return s.isEmpty ? '—' : '${s[0].toUpperCase()}${s.substring(1)}';
    }
  }

  static String _fmt(int n) {
    if (n == 0) return '0';
    final s = n.toString();
    final buf = StringBuffer();
    int c = 0;
    for (int i = s.length - 1; i >= 0; i--) {
      if (c > 0 && c % 3 == 0) buf.write(',');
      buf.write(s[i]);
      c++;
    }
    return buf.toString().split('').reversed.join();
  }

  @override
  Widget build(BuildContext context) {
    final v = item.vehicleDetails;
    final isClosed = item.isEnded;

    // Winning / Losing status.
    // While the auction is live we compare the user's bid to the current
    // highest. Once it has ended we trust the server's bid status
    // (approved = won/leading, rejected = outbid). The chip is hidden for
    // ended auctions with no decisive status.
    final bool hasBid = item.yourBid > 0;
    final String status = item.bidStatus.toLowerCase();
    final bool isWinning = isClosed
        ? (status == 'approved' || status == 'won')
        : hasBid &&
              (item.currentHighestBid <= 0 ||
                  item.yourBid >= item.currentHighestBid);
    final bool isLosing = isClosed
        ? (status == 'rejected' || status == 'lost')
        : hasBid && !isWinning;

    return MyVehicleCard(
      images: v.images,
      vehicleId: v.vehicleId,
      auctionId: item.auctionId,
      title: '${v.make} ${v.model}'.trim().isEmpty
          ? item.auctionTitle
          : '${v.make} ${v.model}',
      subtitle: v.registrationNo.isEmpty
          ? ''
          : '${v.registrationNo}  ·  ${v.year}',
      endAt: item.auctionEndTime,
      isClosed: isClosed,
      isWinning: isWinning,
      isLosing: isLosing,
      hasBid: hasBid,
      badge: MyVehicleStatus(
        label: _statusLabel(context),
        color: _statusColor,
      ),
      yardName: v.yardName,
      yardLocation: v.yardLocation,
      yourBid: v.yourBid,
      currentHighestBid: item.currentHighestBid,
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
          context.l10n.start_price,
          '₹ ${_fmt(v.minimumPrice)}',
          context.l10n.market_value,
          v.marketValue.isNotEmpty ? '₹ ${v.marketValue}' : '',
        ),
        (
          context.l10n.parking_charges,
          v.parkingCharges,
          context.l10n.transaction_fees,
          v.transactionFees,
        ),
        (
          context.l10n.aucBankName,
          v.displayBankName,
          '',
          '',
        ),
        (
          context.l10n.yard_name,
          v.yardName,
          context.l10n.yard_location,
          v.yardLocation,
        ),
      ],
      remarks: v.remarks,
      bidsPlaced: item.userBidCount,
      bidsLeft: v.bidsLeft,
      availableBalance: v.availableBalance,
      minimumNextBid: v.minimumNextBid ?? v.minimumPrice,
      bidIncrement: (v.bidIncrementAmount ?? 0) > 0
          ? v.bidIncrementAmount!
          : 5000,
      onPlaceBid: _placeBid,
      onViewDetails: () => Get.to(() => MyBidDetailView(item: item)),
    );
  }
}


// ─────────────────────────────────────────────────────────────────────────────


// ─────────────────────────────────────────────────────────────────────────────
// Empty / Error states
// ─────────────────────────────────────────────────────────────────────────────

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String message;
  const _EmptyState({required this.icon, required this.message});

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
                color: AppColors.grey500,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _ErrorState({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(32.r),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, color: AppColors.primary, size: 48.r),
            SizedBox(height: 12.h),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 13.sp,
                color: AppColors.grey500,
              ),
            ),
            SizedBox(height: 16.h),
            GradientButton.filled(text: context.l10n.retry, onPressed: onRetry),
          ],
        ),
      ),
    );
  }
}
