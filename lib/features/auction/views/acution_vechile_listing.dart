import '../../../core/design_system/molecules/custom_snackbar.dart';
import '../../../core/design_system/molecules/share_circle_button.dart';
import '../../../core/services/share_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../core/constants/app_assets.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/design_system/molecules/timer_badge.dart';
import '../../../core/design_system/organisms/network_image_carousel.dart';
import '../../../core/design_system/templates/app_layout.dart';
import '../../../core/design_system/tokens/app_radius.dart';
import '../../../core/design_system/tokens/app_spacing.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../routes/app_routes.dart';
import '../../app_tour/screen_tour.dart';
import '../controllers/vehicle_listing_controller.dart';
import '../domain/entities/auction_entity.dart';
import '../models/vehicle_listing.dart';
import 'auction_activity_fab.dart';
import 'bid_status_style.dart';
import '../../../core/design_system/molecules/collapsible_section.dart';
import 'auction_filter_bottom_sheet.dart';
import 'gate_pass_sheet.dart';
import '../services/bid_flow.dart';
import '../../vehicle_reports/vehicle_report_flow.dart';
import '../../vehicle_reports/widgets/get_vehicle_report_box.dart';

class AuctionVehicleListingScreen extends GetView<VehicleListingController> {
  const AuctionVehicleListingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return TourScope(
      tourId: 'auction_listing',
      waitFor: const ['aucListCard'], // wait for the list to load
      spots: (context) => [
        TourSpot(
          'aucListTabs',
          context.l10n.tourAucListTabsTitle,
          context.l10n.tourAucListTabsBody,
          padding: 4,
        ),
        TourSpot(
          'aucListFilter',
          context.l10n.tourAucListFilterTitle,
          context.l10n.tourAucListFilterBody,
          circle: true,
        ),
        TourSpot(
          'aucListCard',
          context.l10n.tourAucListCardTitle,
          context.l10n.tourAucListCardBody,
          padding: 4,
        ),
        TourSpot(
          'aucListBid',
          context.l10n.tourAucListBidTitle,
          context.l10n.tourAucListBidBody,
          padding: 6,
        ),
        TourSpot(
          'aucListWishlist',
          context.l10n.tourAucListWishlistTitle,
          context.l10n.tourAucListWishlistBody,
          padding: 6,
          circle: true,
        ),
      ],
      child: AppLayout(
        title: controller.auctionTitle.isNotEmpty
            ? controller.auctionTitle
            : context.l10n.liveAuctions,
        showBack: true,
        // Listing screens have no bottom nav; the lists pad themselves instead.
        showBottomNav: false,
        headerExtra: _TabAndFilterBar(controller: controller),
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
// Tab bar + filter icon row — passed as headerExtra to AppLayout
// ─────────────────────────────────────────────────────────────────────────────

class _TabAndFilterBar extends StatelessWidget {
  final VehicleListingController controller;
  const _TabAndFilterBar({required this.controller});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // ── Search bar + Filter icon (tucked away while scrolling) ──
        Obx(
          () => CollapsibleSection(
            hidden: controller.chromeHidden.value,
            child: Padding(
          padding: EdgeInsets.fromLTRB(16.w, 4.h, 8.w, 0.h),
          child: Row(
            children: [
              Expanded(
                child: CustomSearchBar(
                  controller: controller.searchController,
                  hint: context.l10n.aucSearchVehicles,
                  showGradientBorder: false,
                  borderColor: AppColors.grey300,
                  height: 40,
                ),
              ),
              GestureDetector(
                onTap: () {
                  controller.backupCurrentFilters();
                  AuctionFilterBottomSheetV2.show(context, controller);
                },
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 10.w),
                  child: TourAnchor(
                    id: 'aucListFilter',
                    child: Image.asset(
                      AppAssets.filterPng,
                      width: 22.r,
                      height: 22.r,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
          ),
        ),
        // ── Tab bar ─────────────────────────────────────────
        TourAnchor(
          id: 'aucListTabs',
          child: SizedBox(
            height: 34.h,
            child: TabBar(
              controller: controller.tabController,
              isScrollable: false,
              labelColor: AppColors.primary,
              unselectedLabelColor: AppColors.grey600,
              indicatorColor: AppColors.primary,
              indicatorWeight: 2,
              dividerColor: AppColors.grey200,
              labelPadding: EdgeInsets.symmetric(horizontal: 4.w),
              tabAlignment: TabAlignment.fill,
              labelStyle: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 11.sp,
                fontWeight: FontWeight.w600,
              ),
              unselectedLabelStyle: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 11.sp,
                fontWeight: FontWeight.w500,
              ),
              tabs: [
                Tab(text: context.l10n.liveTab),
                Tab(text: context.l10n.closingTodayTab),
                Tab(text: context.l10n.upcomingTab),
              ],
            ),
          ),
        ),
      ],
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
          return const _VehicleListSkeleton();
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
        return _VehicleListSkeleton(isUpcoming: tabIndex == 2);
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
// Loading skeleton — mirrors _VehicleCard and the list padding/spacing
// ─────────────────────────────────────────────────────────────────────────────

class _VehicleListSkeleton extends StatelessWidget {
  final bool isUpcoming;
  const _VehicleListSkeleton({this.isUpcoming = false});

  @override
  Widget build(BuildContext context) {
    return SkeletonList(
      count: 5,
      spacing: AppSpacing.s,
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.s,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      itemBuilder: (_, __) => _VehicleCardSkeleton(isUpcoming: isUpcoming),
    );
  }
}

class _VehicleCardSkeleton extends StatelessWidget {
  final bool isUpcoming;
  const _VehicleCardSkeleton({this.isUpcoming = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(
          color: isUpcoming ? AppColors.grey300 : AppColors.grey200,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: AppShimmer(
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SkeletonBox(width: 135.w, height: 108.h, radius: 0),
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(10.w, 8.h, 50.w, 8.h),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SkeletonBox(width: 110.w, height: 14.h),
                            SizedBox(height: 4.h),
                            SkeletonBox(width: 90.w, height: 11.h),
                            Padding(
                              padding: EdgeInsets.only(left: 30.w, top: 10.h),
                              child: SkeletonBox(
                                width: 84.w,
                                height: 26.h,
                                radius: 13,
                              ),
                            ),
                            SizedBox(height: 12.h),
                            SkeletonBox(width: 120.w, height: 9.h),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                if (isUpcoming)
                  Padding(
                    padding: EdgeInsets.fromLTRB(10.w, 6.h, 10.w, 10.h),
                    child: SkeletonBox(height: 32.h, radius: 8),
                  )
                else
                  Padding(
                    padding: EdgeInsets.fromLTRB(10.w, 6.h, 10.w, 4.h),
                    child: Row(
                      children: [
                        Expanded(child: SkeletonBox(height: 30.h, radius: 19)),
                        SizedBox(width: 8.w),
                        SkeletonBox(width: 110.w, height: 30.h, radius: 19),
                      ],
                    ),
                  ),
              ],
            ),
            Positioned(
              top: 8.h,
              right: 8.w,
              child: SkeletonBox.circle(size: 32.r),
            ),
            Positioned(
              top: 8.h + 32.r + 8.h,
              right: 8.w,
              child: SkeletonBox.circle(size: 32.r),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Vehicle Card — matching the screenshot design
// ─────────────────────────────────────────────────────────────────────────────

class _VehicleCard extends StatefulWidget {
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
  State<_VehicleCard> createState() => _VehicleCardState();
}

class _VehicleCardState extends State<_VehicleCard> {
  bool _expanded = false;
  bool _isPlacingBid = false;
  late int _bidAmount;
  late TextEditingController _bidController;
  final FocusNode _bidFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    final v = widget.vehicle;
    // Use minimum_next_bid from API — it's the correct next valid bid amount
    _bidAmount = v.minimumNextBid ?? v.minimumPrice;
    _bidController = TextEditingController(text: _fmt(_bidAmount));
  }

  /// Fresh figures arrived (live poll, push, own bid). If someone else's bid
  /// raised the minimum next bid above the amount in the box, move the box up
  /// to it, unless the user is typing there right now.
  @override
  void didUpdateWidget(covariant _VehicleCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = nextBidAfterUpdate(
      current: _bidAmount,
      newMinimum: widget.vehicle.minimumNextBid ?? widget.vehicle.minimumPrice,
      editing: _bidFocus.hasFocus,
    );
    if (next != _bidAmount) {
      _bidAmount = next;
      _bidController.text = _fmt(_bidAmount);
    }
  }

  @override
  void dispose() {
    _bidFocus.dispose();
    _bidController.dispose();
    super.dispose();
  }

  int get _increment => (widget.vehicle.bidIncrementAmount ?? 0) > 0
      ? widget.vehicle.bidIncrementAmount!
      : widget.bidIncrementAmount > 0
      ? widget.bidIncrementAmount
      : 5000;

  void _decreaseBid() {
    final min = widget.vehicle.minimumNextBid ?? widget.vehicle.minimumPrice;
    final next = _bidAmount - _increment;
    if (next >= min) {
      setState(() {
        _bidAmount = next;
        _bidController.text = _fmt(_bidAmount);
      });
    }
  }

  void _increaseBid() {
    setState(() {
      _bidAmount += _increment;
      _bidController.text = _fmt(_bidAmount);
    });
  }

  void _onBidTextChanged(String raw) {
    final cleaned = raw.replaceAll(',', '').replaceAll('₹', '').trim();
    final parsed = int.tryParse(cleaned);
    if (parsed != null) {
      _bidAmount = parsed;
    }
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.vehicle;
    final bool hasBid = v.yourBid > 0;
    final bool isWinning =
        hasBid &&
        (v.currentHighestBid == null || v.yourBid >= v.currentHighestBid!);
    final bool isLosing = hasBid && !isWinning;
    final bool isUpcoming = widget.isUpcoming;

    final cardBorderColor = isUpcoming
        ? AppColors.grey300
        : isWinning
        ? BidStatusStyle.win
        : isLosing
        ? BidStatusStyle.lose
        : AppColors.grey200;

    return Container(
      decoration: BoxDecoration(
        // Whole card tinted green while winning, red while losing.
        color: isUpcoming
            ? Colors.white
            : BidStatusStyle.cardBackground(isWinning: isWinning, isLosing: isLosing),
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: cardBorderColor, width: hasBid ? 1.5 : 1.0),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 8,
            spreadRadius: 0,
            offset: const Offset(0, 2),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 4,
            spreadRadius: 0,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ─────────────────────────────────────────────────
              // ROW 1: Image | Make · Reg · See More
              // ─────────────────────────────────────────────────
              // The text sets the row height (never under 108); the photo fills
              // the whole left side, so no empty space shows under it.
              Stack(
                children: [
                  // Image panel
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    width: 135.w,
                    child: Stack(
                      fit: StackFit.expand,
                      clipBehavior: Clip.none,
                      children: [
                        NetworkImageCarousel(
                          imageUrls: v.images,
                          height: double.infinity,
                        ),
                        // Timer badge — top-left, arrow notch points right
                        Positioned(
                          top: 4.h,
                          left: 0,
                          child: ExcludeSemantics(
                            child: TimerBadge(
                              endAt: v.auctionEndDate,
                              mirrored: true,
                            ),
                          ),
                        ),
                        // Share — bottom right of the image
                        Positioned(
                          bottom: 6.r,
                          right: 6.r,
                          child: ShareCircleButton(
                            size: 30.r,
                            onShare: () async {
                              if (!Get.isRegistered<ShareService>()) return;
                              await ShareService.to.shareAuctionVehicle(
                                vehicleId: v.vehicleId,
                                name: '${v.make} ${v.model}'.trim(),
                                auctionId: v.auctionId,
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Right panel
                  ConstrainedBox(
                    constraints: BoxConstraints(minHeight: 108.h),
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(145.w, 8.h, 10.w, 8.h),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          // Make + Model
                          Text(
                            '${v.make} ${v.model}',
                            style: TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: 13.sp,
                              fontWeight: FontWeight.w600,
                              color: AppColors.black,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          SizedBox(height: 2.h),
                          // Reg · Year
                          Text(
                            '${v.registrationNo}  ·  ${v.year}',
                            style: TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: 11.sp,
                              color: AppColors.grey600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          // Bank / NBFC selling the vehicle
                          if (v.displayBankName.isNotEmpty) ...[
                            SizedBox(height: 2.h),
                            Row(
                              children: [
                                Icon(
                                  Icons.account_balance_outlined,
                                  size: 11.sp,
                                  color: AppColors.primary,
                                ),
                                SizedBox(width: 4.w),
                                Expanded(
                                  child: Text(
                                    v.displayBankName,
                                    style: TextStyle(
                                      fontFamily: 'Montserrat',
                                      fontSize: 11.sp,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.primary,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ],

                          // See More / Less pill
                          GestureDetector(
                            onTap: () => setState(() => _expanded = !_expanded),
                            child: Container(
                              constraints: BoxConstraints(minHeight: 26.h),
                              padding: EdgeInsets.symmetric(horizontal: 10.w),
                              margin: EdgeInsets.only(left: 30.w, top: 10.h),
                              decoration: BoxDecoration(
                                border: Border.all(
                                  width: 1.0,
                                  color: AppColors.grey400,
                                ),
                                borderRadius: BorderRadius.circular(13.r),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      _expanded
                                          ? context.l10n.aucSeeLess
                                          : context.l10n.seeMore,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'Montserrat',
                                        fontSize: 11.sp,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.black,
                                      ),
                                    ),
                                  ),
                                  SizedBox(width: 3.w),
                                  Icon(
                                    _expanded
                                        ? Icons.keyboard_arrow_up_rounded
                                        : Icons.keyboard_arrow_down_rounded,
                                    size: 16.r,
                                    color: AppColors.black,
                                  ),
                                ],
                              ),
                            ),
                          ),

                          SizedBox(height: 12.h),

                          // Remarks row — always visible: a highlighted
                          // winning / losing pill once the user has bid.
                          if (hasBid && !isUpcoming)
                            Center(
                              child: BidStatusPill(
                                isWinning: isWinning,
                                label: isWinning
                                    ? context.l10n.aucYouAreWinning
                                    : context.l10n.aucYouAreLosing,
                              ),
                            )
                          else
                          Center(
                            child: RichText(
                              text: TextSpan(
                                style: TextStyle(
                                  fontFamily: 'Montserrat',
                                  fontSize: 8.sp,
                                  color: AppColors.grey700,
                                ),
                                children: [
                                  if (hasBid)
                                    TextSpan(
                                      text: isWinning
                                          ? context.l10n.aucYouAreWinning
                                          : context.l10n.aucYouAreLosing,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        color: isWinning
                                            ? const Color(0xFF2E7D32)
                                            : const Color(0xFFC62828),
                                      ),
                                    )
                                  else
                                    TextSpan(
                                      text: context.l10n
                                          .aucStartBiddingStartPrice(
                                            _fmt(v.minimumPrice),
                                          ),
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.secondary,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),

              // ─────────────────────────────────────────────────
              // EXPANDED DETAILS
              // ─────────────────────────────────────────────────
              if (_expanded)
                Padding(
                  padding: EdgeInsets.fromLTRB(12.w, 4.h, 12.w, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _OptGridRow(
                        context.l10n.aucBankName,
                        v.displayBankName,
                        '',
                        '',
                      ),
                      _OptGridRow(
                        context.l10n.rc_availability,
                        v.rcAvailability,
                        context.l10n.repo_date,
                        v.repoDate,
                      ),
                      _OptGridRow(
                        context.l10n.chassis_no,
                        v.chassisNo,
                        context.l10n.engine_no,
                        v.engineNo,
                      ),
                      _OptGridRow(
                        context.l10n.registered_rto,
                        v.registeredRto,
                        context.l10n.transmission,
                        v.transmission,
                      ),
                      _OptGridRow(
                        context.l10n.variant,
                        v.variant,
                        context.l10n.colour,
                        v.colour,
                      ),
                      _OptGridRow(
                        context.l10n.fuel_type,
                        v.fuelType,
                        context.l10n.owner,
                        v.owner,
                      ),
                      _OptGridRow(
                        context.l10n.aucContactPerson,
                        v.contactPersonName,
                        context.l10n.aucMobile,
                        v.contactPersonNumber,
                      ),
                      // _OptGridRow(
                      //   context.l10n.start_price,
                      //   '₹ ${_fmt(v.minimumPrice)}',
                      //   context.l10n.aucHighestBid,
                      //   v.currentHighestBid != null
                      //       ? '₹ ${_fmt(v.currentHighestBid!)}'
                      //       : context.l10n.aucNoBids,
                      // ),
                      _OptGridRow(
                        context.l10n.parking_charges,
                        v.parkingCharges,
                        context.l10n.transaction_fees,
                        v.transactionFees,
                      ),
                      _OptGridRow(
                        context.l10n.yard_name,
                        v.yardName,
                        context.l10n.yard_location,
                        v.yardLocation,
                      ),
                      if (v.remarks.isNotEmpty)
                        Padding(
                          padding: EdgeInsets.only(bottom: 6.h),
                          child: _Cell(
                            label: context.l10n.remarks,
                            value: v.remarks,
                          ),
                        ),
                      SizedBox(height: 4.h),
                      Container(
                        width: double.infinity,
                        padding: EdgeInsets.symmetric(
                          horizontal: 12.w,
                          vertical: 8.h,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.grey100,
                          borderRadius: BorderRadius.circular(8.r),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Flexible(
                              child: Text(
                                '${context.l10n.availableBuyingLimit}: ',
                                style: TextStyle(
                                  fontFamily: 'Montserrat',
                                  fontSize: 12.sp,
                                  color: AppColors.grey600,
                                ),
                              ),
                            ),
                            Text(
                              '₹ ${_fmt(v.availableBalance)}',
                              style: TextStyle(
                                fontFamily: 'Montserrat',
                                fontSize: 12.sp,
                                fontWeight: FontWeight.w600,
                                color: AppColors.black,
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: 8.h),
                      Row(
                        children: [
                          Expanded(
                            child: _BidChip(
                              label: context.l10n.your_bid,
                              value: v.yourBid > 0
                                  ? '₹ ${_fmt(v.yourBid)}'
                                  : '₹ 0',
                            ),
                          ),
                          SizedBox(width: 8.w),
                          Expanded(
                            child: _BidChip(
                              label: context.l10n.bids_left,
                              value: v.bidsLeft.toString(),
                            ),
                          ),
                          SizedBox(width: 8.w),
                          Expanded(
                            child: _BidChip(
                              label: context.l10n.aucBids,
                              value: v.bidsReceived.toString(),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 8.h),
                      Align(
                        alignment: Alignment.centerRight,
                        child: GatePassButton(vehicle: v),
                      ),
                      SizedBox(height: 6.h),
                    ],
                  ),
                ),

              // Start Price + Highest Bid — shown only when expanded
              if (_expanded)
                Padding(
                  padding: EdgeInsets.fromLTRB(10.w, 4.h, 10.w, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: _BidChip(
                          label: context.l10n.start_price,
                          value: '₹ ${_fmt(v.minimumPrice)}',
                        ),
                      ),
                      SizedBox(width: 8.w),
                      Expanded(
                        child: _BidChip(
                          label: context.l10n.aucHighestBid,
                          value: (v.currentHighestBid ?? 0) > 0
                              ? '₹ ${_fmt(v.currentHighestBid!)}'
                              : context.l10n.aucNoBids,
                        ),
                      ),
                    ],
                  ),
                ),

              // ─────────────────────────────────────────────────
              // BID ROW + REMARKS — hidden for upcoming auctions
              // ─────────────────────────────────────────────────
              if (isUpcoming)
                Padding(
                  padding: EdgeInsets.fromLTRB(10.w, 6.h, 10.w, 10.h),
                  child: Container(
                    width: double.infinity,
                    padding: EdgeInsets.symmetric(vertical: 8.h),
                    decoration: BoxDecoration(
                      color: AppColors.grey100,
                      borderRadius: BorderRadius.circular(8.r),
                      border: Border.all(color: AppColors.grey300),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.schedule_rounded,
                          size: 14.r,
                          color: AppColors.grey600,
                        ),
                        SizedBox(width: 6.w),
                        Flexible(
                          child: Text(
                            context.l10n.aucUpcomingBiddingNotStarted,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: 11.sp,
                              fontWeight: FontWeight.w600,
                              color: AppColors.grey600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else ...[
                // BID ROW: ⊖  ₹ amount  ⊕   |   PLACE BID
                Padding(
                  padding: EdgeInsets.fromLTRB(10.w, 6.h, 10.w, 4.h),
                  child: Row(
                    children: [
                      // Amount box gets 3/5 of the row so long amounts fit.
                      Expanded(
                        flex: 3,
                        child: Container(
                          height: 30.h,
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: AppColors.grey300,
                              width: 1.0,
                            ),
                            borderRadius: BorderRadius.circular(19.r),
                          ),
                          child: Row(
                            children: [
                              GestureDetector(
                                onTap: _decreaseBid,
                                behavior: HitTestBehavior.opaque,
                                child: Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 8.w,
                                  ),
                                  child: Icon(
                                    Icons.remove_circle_outline_rounded,
                                    size: 20.r,
                                    color: AppColors.grey700,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: TextField(
                                  controller: _bidController,
                                  focusNode: _bidFocus,
                                  keyboardType: TextInputType.number,
                                  textAlign: TextAlign.center,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                  onChanged: _onBidTextChanged,
                                  style: TextStyle(
                                    fontFamily: 'Montserrat',
                                    fontSize: 13.sp,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.black,
                                  ),
                                  decoration: InputDecoration(
                                    prefixText: '₹ ',
                                    prefixStyle: TextStyle(
                                      fontFamily: 'Montserrat',
                                      fontSize: 13.sp,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.black,
                                    ),
                                    border: InputBorder.none,
                                    enabledBorder: InputBorder.none,
                                    focusedBorder: InputBorder.none,
                                    isDense: true,
                                    contentPadding: EdgeInsets.zero,
                                  ),
                                ),
                              ),
                              GestureDetector(
                                onTap: _increaseBid,
                                behavior: HitTestBehavior.opaque,
                                child: Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 8.w,
                                  ),
                                  child: Icon(
                                    Icons.add_circle_outline_rounded,
                                    size: 20.r,
                                    color: AppColors.grey700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      SizedBox(width: 8.w),
                      Flexible(
                        flex: 2,
                        child: TourAnchor(
                          id: 'aucListBid',
                            child: GestureDetector(
                            onTap: _isPlacingBid
                                ? null
                                : () => _placeBid(context),
                            child: Container(
                              constraints: BoxConstraints(minHeight: 28.h),
                              padding: EdgeInsets.symmetric(horizontal: 10.w),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: _isPlacingBid
                                      ? [
                                          const Color(0xFFAA5555),
                                          const Color(0xFF884444),
                                        ]
                                      : [
                                          AppColors.ctaGradientStart,
                                          AppColors.ctaGradientEnd,
                                        ],
                                ),
                                borderRadius: BorderRadius.circular(19.r),
                              ),
                              alignment: Alignment.center,
                              child: _isPlacingBid
                                  ? SizedBox(
                                      width: 18.r,
                                      height: 18.r,
                                      child: const CircularProgressIndicator(
                                        color: Colors.white,
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        context.l10n.placeBid.toUpperCase(),
                                        maxLines: 1,
                                        style: TextStyle(
                                          fontFamily: 'Montserrat',
                                          fontSize: 12.sp,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.white,
                                          letterSpacing: 0.8,
                                        ),
                                      ),
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ], // end else (upcoming guard)

              // Get RC / challan / valuation for this vehicle (paid report).
              GetVehicleReportBox(
                vehicleNumber: v.registrationNo,
                source: VehicleReportSource.auction,
                sourceRef: v.vehicleId,
                compact: true,
                margin: EdgeInsets.fromLTRB(10.w, 0, 10.w, 10.h),
              ),
            ],
          ),
          // Heart / share / watch — one evenly spaced column at the top right of the card.
          // Size and gaps use the same unit (.r) so the spacing stays equal on every screen.
          Positioned(
            top: 8.r,
            right: 8.r,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TourAnchor(
                  id: 'aucListWishlist',
                  child: WishlistButton(
                    isWishlisted: v.isWishlisted,
                    onTap: () => widget.controller.toggleWishlist(v),
                    size: 30.r,
                  ),
                ),
                SizedBox(height: 6.r),
                WatchlistButton(
                  isWatchlisted: v.isWatchlisted,
                  onTap: () => widget.controller.toggleWatchlist(v),
                  size: 30.r,
                  tooltip: context.l10n.aucWatchlist,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _placeBid(BuildContext context) async {
    setState(() => _isPlacingBid = true);
    final error = await widget.controller.placeBid(
      vehicle: widget.vehicle,
      bidAmount: _bidAmount,
    );
    if (mounted) setState(() => _isPlacingBid = false);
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
}

// ─────────────────────────────────────────────────────────────────────────────
// Mini info row inside the card header (icon + text)
// ─────────────────────────────────────────────────────────────────────────────

class _MiniInfo extends StatelessWidget {
  final IconData icon;
  final String text;
  const _MiniInfo({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 11.r, color: AppColors.grey500),
        SizedBox(width: 4.w),
        Expanded(
          child: Text(
            text.isNotEmpty ? text : '—',
            style: TextStyle(
              fontFamily: 'Montserrat',
              fontSize: 10.sp,
              color: AppColors.grey700,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 2-column detail grid row
// ─────────────────────────────────────────────────────────────────────────────

class _GridRow extends StatelessWidget {
  final String label1;
  final String value1;
  final String label2;
  final String value2;
  final bool singleLine;
  const _GridRow(
    this.label1,
    this.value1,
    this.label2,
    this.value2, {
    this.singleLine = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _Cell(label: label1, value: value1, singleLine: singleLine),
        ),
        SizedBox(width: 8.w),
        if (label2.isNotEmpty)
          Expanded(
            child: _Cell(label: label2, value: value2, singleLine: singleLine),
          )
        else
          const Expanded(child: SizedBox()),
      ],
    );
  }
}

/// Like _GridRow but skips itself if both values are blank/dash/zero
class _OptGridRow extends StatelessWidget {
  final String label1;
  final String value1;
  final String label2;
  final String value2;
  const _OptGridRow(this.label1, this.value1, this.label2, this.value2);

  static bool _isEmpty(String v) {
    final t = v.trim();
    return t.isEmpty ||
        t == '—' ||
        t == '-' ||
        t == '0' ||
        t == '0.0' ||
        t == '0.00';
  }

  @override
  Widget build(BuildContext context) {
    final v1empty = _isEmpty(value1);
    final v2empty = label2.isEmpty || _isEmpty(value2);
    // Skip entire row if both sides are empty
    if (v1empty && v2empty) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.only(bottom: 6.h),
      child: Row(
        children: [
          if (!v1empty)
            Expanded(
              child: _Cell(label: label1, value: value1),
            )
          else
            const Expanded(child: SizedBox()),
          SizedBox(width: 8.w),
          if (!v2empty && label2.isNotEmpty)
            Expanded(
              child: _Cell(label: label2, value: value2),
            )
          else
            const Expanded(child: SizedBox()),
        ],
      ),
    );
  }
}

class _Cell extends StatelessWidget {
  final String label;
  final String value;
  final bool singleLine;
  const _Cell({
    required this.label,
    required this.value,
    this.singleLine = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontFamily: 'Montserrat',
            fontSize: 12.sp,
            color: AppColors.black,
            fontWeight: FontWeight.w400,
          ),
        ),

        Text(
          value.isNotEmpty ? value : '—',
          style: TextStyle(
            fontFamily: 'Montserrat',
            fontSize: 12.sp,
            fontWeight: FontWeight.w600,
            color: AppColors.black,
          ),
          maxLines: singleLine ? 1 : 6,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────

class _CircleBidButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _CircleBidButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40.r,
        height: 40.r,
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.grey400),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: 20.r, color: AppColors.black),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Filter bottom sheet: Category, State, City, Client Name (bank)
// One searchable box per filter (CustomAutocompleteField): type to search, pick a match
// ─────────────────────────────────────────────────────────────────────────────

class AuctionFilterBottomSheetV2 extends StatefulWidget {
  final VehicleListingController ctrl;
  const AuctionFilterBottomSheetV2({super.key, required this.ctrl});

  static Future<void> show(
    BuildContext context,
    VehicleListingController ctrl,
  ) {
    ctrl.backupCurrentFilters();
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AuctionFilterBottomSheetV2(ctrl: ctrl),
    );
  }

  @override
  State<AuctionFilterBottomSheetV2> createState() =>
      _AuctionFilterBottomSheetV2State();
}

class _AuctionFilterBottomSheetV2State
    extends State<AuctionFilterBottomSheetV2> {
  VehicleListingController get ctrl => widget.ctrl;

  // One text box per filter: type to search, pick from the matches.
  late final TextEditingController _categoryText;
  late final TextEditingController _stateText;
  late final TextEditingController _cityText;
  late final TextEditingController _bankText;

  /// Same field height as the Buy & Sell, Insurance and Finance forms.
  double get _fieldHeight => 40.h;

  @override
  void initState() {
    super.initState();
    _categoryText = TextEditingController(
      text: _categoryLabel(ctrl.selectedCategory.value),
    );
    _stateText = TextEditingController(
      text: ctrl.selectedState.value?.stateName ?? '',
    );
    _cityText = TextEditingController(
      text: ctrl.selectedCity.value?['city_name'] ?? '',
    );
    _bankText = TextEditingController(text: ctrl.selectedBank.value ?? '');
    // Re-opened with a state already picked: make sure its cities are there.
    final st = ctrl.selectedState.value;
    if (st != null && ctrl.cities.isEmpty && st.stateId.isNotEmpty) {
      ctrl.fetchCities(st.stateId);
    }
  }

  @override
  void dispose() {
    _categoryText.dispose();
    _stateText.dispose();
    _cityText.dispose();
    _bankText.dispose();
    super.dispose();
  }

  String _categoryLabel(String? value) {
    if (value == null || value.isEmpty) return '';
    for (final c in ctrl.categories) {
      if (c['value'] == value) return _categoryName(c);
    }
    return value;
  }

  static String _categoryName(Map<String, String> c) {
    final label = c['label'] ?? '';
    return label.isNotEmpty ? label : (c['value'] ?? '');
  }

  @override
  Widget build(BuildContext context) {
    // Lift the sheet above the keyboard while typing in a filter box.
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
      height: MediaQuery.of(context).size.height * 0.62,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
      ),
      child: Column(
        children: [
          // Handle
          Container(
            margin: EdgeInsets.only(top: 12.h),
            width: 40.w,
            height: 4.h,
            decoration: BoxDecoration(
              color: AppColors.grey300,
              borderRadius: BorderRadius.circular(2.r),
            ),
          ),
          // Header
          Padding(
            padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 8.h),
            child: Row(
              children: [
                Icon(Icons.tune_rounded, color: AppColors.primary, size: 22.r),
                SizedBox(width: 8.w),
                Expanded(
                  child: Text(
                    context.l10n.filterAuctions,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Montserrat',
                      fontSize: 17.sp,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Obx(
                  () => ctrl.hasActiveFilters
                      ? GestureDetector(
                          onTap: () {
                            ctrl.resetFilters();
                            Get.back();
                          },
                          child: Text(
                            context.l10n.clearFilters,
                            style: TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: 13.sp,
                              color: AppColors.error,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        )
                      : const SizedBox(),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: AppColors.grey200),
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(16.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Category
                  Obx(
                    () => CustomAutocompleteField<Map<String, String>>(
                      controller: _categoryText,
                      options: ctrl.categories
                          .where((c) => (c['value'] ?? '').isNotEmpty)
                          .toList(),
                      label: context.l10n.category,
                      placeholder: context.l10n.aucAllCategories,
                      prefixIcon: Icons.category_outlined,
                      height: _fieldHeight,
                      isLoading: ctrl.isLoadingCategories.value,
                      displayStringForOption: _categoryName,
                      onSelected: (c) =>
                          ctrl.selectedCategory.value = c?['value'],
                      searchHint: context.l10n.coreSearchEllipsis,
                    ),
                  ),
                  SizedBox(height: 20.h),

                  // State
                  Obx(
                    () => CustomAutocompleteField<StateByRegionEntity>(
                      controller: _stateText,
                      options: ctrl.statesByRegion.toList(),
                      label: context.l10n.state,
                      placeholder: context.l10n.aucAllStates,
                      prefixIcon: Icons.location_city_outlined,
                      isLoading: ctrl.isLoadingStatesByRegion.value,
                      height: _fieldHeight,
                      displayStringForOption: (s) => s.stateName,
                      onSelected: (s) {
                        if (s?.stateId != ctrl.selectedState.value?.stateId) {
                          _cityText.clear();
                        }
                        ctrl.onFilterStateSelected(s);
                      },
                      searchHint: context.l10n.coreSearchEllipsis,
                    ),
                  ),
                  SizedBox(height: 20.h),

                  // City: the chosen state's cities (GET /location/cities).
                  Obx(() {
                    final hasState = ctrl.selectedState.value != null;
                    return CustomAutocompleteField<Map<String, String>>(
                      controller: _cityText,
                      options: ctrl.cities.toList(),
                      label: context.l10n.city,
                      placeholder: hasState
                          ? context.l10n.aucAllCities
                          : context.l10n.aucSelectStateFirst,
                      prefixIcon: Icons.location_on_outlined,
                      isLoading: ctrl.isLoadingCities.value,
                      enabled: hasState,
                      height: _fieldHeight,
                      displayStringForOption: (c) => c['city_name'] ?? '',
                      onSelected: (c) => ctrl.selectedCity.value = c,
                      searchHint: context.l10n.coreSearchEllipsis,
                    );
                  }),
                  SizedBox(height: 20.h),

                  // Bank Name (bank / NBFC): only banks live in this
                  // category and tab, so every choice has vehicles to show.
                  Obx(
                    () => CustomAutocompleteField<String>(
                      controller: _bankText,
                      options: ctrl.banks.toList(),
                      label: context.l10n.aucBankName,
                      placeholder: 'All Banks',
                      prefixIcon: Icons.account_balance_outlined,
                      isLoading: ctrl.isLoadingBanks.value,
                      height: _fieldHeight,
                      displayStringForOption: (b) => b,
                      onSelected: (b) => ctrl.selectedBank.value = b,
                      searchHint: context.l10n.coreSearchEllipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Apply / Cancel buttons — lifted above the Android navigation bar
          // (3-button / gesture bar) so they are never hidden behind it.
          Padding(
            padding: EdgeInsets.fromLTRB(
              16.w,
              8.h,
              16.w,
              16.h + MediaQuery.of(context).viewPadding.bottom,
            ),
            // Same compact, centred pair as the Buy & Sell filter sheet.
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                GradientButton.outlined(
                  text: context.l10n.cancel,
                  onPressed: () {
                    ctrl.restoreFilters();
                    Get.back();
                  },
                  width: 140.w,
                  height: 36.h,
                  fontSize: 14.sp,
                ),
                SizedBox(width: 12.w),
                GradientButton.filled(
                  text: context.l10n.aucApply,
                  onPressed: () {
                    ctrl.applyFilters();
                    Get.back();
                  },
                  width: 140.w,
                  height: 36.h,
                  fontSize: 14.sp,
                ),
              ],
            ),
          ),
        ],
      ),
    ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Bid info chip (label + bold value, optional sub-label)
// ─────────────────────────────────────────────────────────────────────────────

class _BidChip extends StatelessWidget {
  final String label;
  final String value;

  const _BidChip({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(minHeight: 36.h),
      decoration: BoxDecoration(
        color: AppColors.grey200,
        border: Border.all(color: AppColors.grey300),
        borderRadius: BorderRadius.circular(10.r),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Montserrat',
              fontSize: 10.sp,
              color: AppColors.grey500,
            ),
          ),

          Text(
            value,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Montserrat',
              fontSize: 12.sp,
              fontWeight: FontWeight.w600,
              color: AppColors.black,
            ),
          ),
        ],
      ),
    );
  }
}


/// Bid box value after new figures arrive: raised to [newMinimum] when it fell
/// below it (someone outbid), otherwise left as the user set it. Untouched while
/// the user is typing in it.
@visibleForTesting
int nextBidAfterUpdate({
  required int current,
  required int newMinimum,
  required bool editing,
}) {
  if (editing) return current;
  return current < newMinimum ? newMinimum : current;
}
