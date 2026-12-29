import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../core/constants/app_assets.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/design_system/molecules/collapsible_section.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../app_tour/screen_tour.dart';

/// First-visit tour of a vehicle list (live or salvage: shown once for both).
class AuctionListingTour extends StatelessWidget {
  final Widget child;
  const AuctionListingTour({super.key, required this.child});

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
      child: child,
    );
  }
}

/// Search box, filter button and tabs above a vehicle list. The search row tucks away while scrolling.
class AuctionListHeader extends StatelessWidget {
  final TextEditingController searchController;
  final RxBool hidden;
  final TabController tabController;
  final VoidCallback onFilter;
  const AuctionListHeader({
    super.key,
    required this.searchController,
    required this.hidden,
    required this.tabController,
    required this.onFilter,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // ── Search bar + Filter icon (tucked away while scrolling) ──
        Obx(
          () => CollapsibleSection(
            hidden: hidden.value,
            child: Padding(
              padding: EdgeInsets.fromLTRB(16.w, 4.h, 8.w, 0.h),
              child: Row(
                children: [
                  Expanded(
                    child: CustomSearchBar(
                      controller: searchController,
                      hint: context.l10n.aucSearchVehicles,
                      showGradientBorder: false,
                      borderColor: AppColors.grey300,
                      height: 40,
                    ),
                  ),
                  GestureDetector(
                    onTap: onFilter,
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
          child: AuctionTabBar(controller: tabController),
        ),
      ],
    );
  }
}

/// Live / Closing today / Upcoming tabs above a vehicle list.
class AuctionTabBar extends StatelessWidget {
  final TabController controller;
  const AuctionTabBar({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 34.h,
      child: TabBar(
        controller: controller,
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
    );
  }
}
