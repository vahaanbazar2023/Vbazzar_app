import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/design_system/molecules/share_circle_button.dart';
import '../../../core/services/share_service.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/design_system/organisms/network_image_carousel.dart';
import '../../../core/design_system/templates/app_layout.dart';
import '../../../core/design_system/tokens/app_radius.dart';
import '../../../core/design_system/tokens/app_spacing.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../routes/app_routes.dart';
import '../../../theme/app_fonts.dart';
import '../../app_tour/screen_tour.dart';
import '../../buy_and_sell/domain/entities/paginated_buy_vehicles_response.dart';
import '../controllers/approved_vehicle_controller.dart';
import '../domain/entities/approved_vehicle_category_entity.dart';
import '../domain/entities/approved_vehicle_listing_entity.dart';
import '../../../core/ads/ad_tap_actions.dart';

class VehicleListingsScreen extends StatefulWidget {
  const VehicleListingsScreen({super.key});

  @override
  State<VehicleListingsScreen> createState() => _VehicleListingsScreenState();
}

class _VehicleListingsScreenState extends State<VehicleListingsScreen> {
  final _scrollController = ScrollController();
  late final ApprovedVehicleController ctrl;
  late final ApprovedVehicleCategoryEntity category;

  @override
  void initState() {
    super.initState();
    ctrl = Get.find<ApprovedVehicleController>();
    final args = Get.arguments as Map<String, dynamic>;
    category = args['category'] as ApprovedVehicleCategoryEntity;
    // Clear old listings immediately so shimmer shows for new category
    ctrl.listings.clear();
    ctrl.listingsError.value = '';
    ctrl.fetchListings(categoryType: category.categoryCode);
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    final maxScroll = _scrollController.position.maxScrollExtent;
    final current = _scrollController.position.pixels;
    final threshold = maxScroll * 0.9;
    final thresholdPx = maxScroll - 50.0;
    final trigger = threshold < thresholdPx ? threshold : thresholdPx;
    if (current >= trigger) {
      ctrl.loadMoreListings();
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TourScope(
      tourId: 'approved_listing',
      waitFor: const ['appr_list_card'], // wait for the list to load
      spots: (context) => [
        TourSpot(
          'appr_list_card',
          context.l10n.tourApprListCardTitle,
          context.l10n.tourApprListCardBody,
        ),
        TourSpot(
          'appr_list_price',
          context.l10n.tourApprListPriceTitle,
          context.l10n.tourApprListPriceBody,
          padding: 4,
        ),
        TourSpot(
          'appr_list_details',
          context.l10n.tourApprListDetailsTitle,
          context.l10n.tourApprListDetailsBody,
          padding: 4,
        ),
        TourSpot(
          'appr_list_share',
          context.l10n.tourApprListShareTitle,
          context.l10n.tourApprListShareBody,
          padding: 4,
          circle: true,
        ),
      ],
      child: AppLayout(
        title: category.categoryName,
        subtitle: context.l10n.approvedVehiclesAvailable,
        // Listing screens have no bottom nav; the list pads itself instead.
        showBottomNav: false,
        body: Obx(() {
          if (ctrl.isLoadingListings.value && ctrl.listings.isEmpty) {
            return _buildShimmerList();
          }
          if (ctrl.listingsError.value.isNotEmpty && ctrl.listings.isEmpty) {
            return _buildErrorState();
          }
          if (ctrl.listings.isEmpty) {
            return _buildEmptyState();
          }
          return RefreshIndicator(
            color: AppColors.primary,
            onRefresh: () => ctrl.fetchListings(
              categoryType: category.categoryCode,
              isRefresh: true,
            ),
            child: ListView.builder(
              controller: _scrollController,
              // No floating button here: clear the home indicator only.
              padding: EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.md + MediaQuery.paddingOf(context).bottom,
              ),
              itemCount:
                  ctrl.listings.length +
                  _apprAdCount(ctrl) +
                  (ctrl.isLoadingMoreListings.value ? 1 : 0),
              itemBuilder: (context, index) {
                final totalVehicles = ctrl.listings.length;
                final totalAds = _apprAdCount(ctrl);
                if (index == totalVehicles + totalAds) {
                  return Padding(
                    padding: EdgeInsets.symmetric(vertical: 16.h),
                    child: const Center(
                      child: CircularProgressIndicator(
                        color: AppColors.primary,
                      ),
                    ),
                  );
                }
                final resolved = _resolveApprItem(index, ctrl);
                if (resolved is ListingAd) {
                  return Padding(
                    padding: EdgeInsets.only(bottom: AppSpacing.md),
                    child: _ApprAdBanner(ad: resolved),
                  );
                }
                final listing = resolved as ApprovedVehicleListingEntity;
                return Padding(
                  padding: EdgeInsets.only(bottom: AppSpacing.md),
                  child: TourAnchor(
                    id: 'appr_list_card',
                    child: _VehicleListingCard(
                      listing: listing,
                      onTap: () => Get.toNamed(
                        AppRoutes.approvedVehicleDetail,
                        arguments: {'listing': listing},
                      ),
                    ),
                  ),
                );
              },
            ),
          );
        }),
      ),
    );
  }

  Widget _buildShimmerList() {
    return SkeletonList(
      count: 4,
      padding: EdgeInsets.all(AppSpacing.md),
      spacing: AppSpacing.md,
      itemBuilder: (_, __) => const _ShimmerCard(),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.error_outline_rounded,
              size: 48.w,
              color: AppColors.error,
            ),
            SizedBox(height: 12.h),
            Text(
              ctrl.listingsError.value,
              style: AppFonts.bodyMedium.copyWith(
                color: AppColors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 16.h),
            GestureDetector(
              onTap: () => ctrl.fetchListings(
                categoryType: category.categoryCode,
                isRefresh: true,
              ),
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 10.h),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(8.r),
                ),
                child: Text(
                  context.l10n.retry,
                  style: AppFonts.bodyMedium.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.directions_car_outlined,
              size: 56.w,
              color: AppColors.grey400,
            ),
            SizedBox(height: 12.h),
            Text(
              context.l10n.noVehiclesAvailable,
              style: AppFonts.bodyMedium.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            SizedBox(height: 8.h),
            Text(
              context.l10n.pullDownToRefresh,
              style: AppFonts.bodySmall.copyWith(color: AppColors.textDisabled),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Vehicle Listing Card
// ─────────────────────────────────────────────────────────────────────────────

class _VehicleListingCard extends StatelessWidget {
  final ApprovedVehicleListingEntity listing;
  final VoidCallback onTap;

  const _VehicleListingCard({required this.listing, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final imageUrls =
        listing.files?.images
            .map((f) => f.fileUrl)
            .where((u) => u.isNotEmpty)
            .toList() ??
        [];

    final title = listing.registrationNumber.isNotEmpty
        ? listing.registrationNumber
        : listing.assetDescription;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: AppColors.grey200),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Image ────────────────────────────────────────────
            ClipRRect(
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(AppRadius.lg),
                topRight: Radius.circular(AppRadius.lg),
              ),
              child: Stack(
                children: [
                  imageUrls.isNotEmpty
                      ? NetworkImageCarousel(
                          imageUrls: imageUrls,
                          height: 180.h,
                        )
                      : Container(
                          height: 180.h,
                          color: AppColors.grey100,
                          child: Center(
                            child: Icon(
                              Icons.directions_car_outlined,
                              size: 48.r,
                              color: AppColors.grey400,
                            ),
                          ),
                        ),
                  // Share — top right of the image
                  Positioned(
                    top: 10,
                    right: 10,
                    child: TourAnchor(
                      id: 'appr_list_share',
                      child: ShareCircleButton(
                        onShare: () async {
                          if (!Get.isRegistered<ShareService>()) return;
                          final name = listing.displayTitle.isNotEmpty
                              ? listing.displayTitle
                              : title;
                          await ShareService.to.shareApprovedVehicle(
                            approvedVehicleId: listing.approvedVehicleId,
                            name: name,
                            year: listing.yearOfManufacturing,
                            price: listing.price,
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // ── Details ──────────────────────────────────────────
            Padding(
              padding: EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Title
                  Text(
                    title,
                    style: TextStyle(
                      fontFamily: 'Montserrat',
                      fontSize: 15.sp,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  SizedBox(height: AppSpacing.xs),
                  // Description subtitle
                  if (listing.assetDescription.isNotEmpty &&
                      listing.assetDescription != title)
                    Padding(
                      padding: EdgeInsets.only(bottom: AppSpacing.xs),
                      child: Text(
                        listing.assetDescription,
                        style: TextStyle(
                          fontFamily: 'Montserrat',
                          fontSize: 12.sp,
                          color: AppColors.grey500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  // Bank / NBFC selling the vehicle (same style as auction cards)
                  if (listing.displayBankName.isNotEmpty)
                    Padding(
                      padding: EdgeInsets.only(bottom: AppSpacing.xs),
                      child: Row(
                        children: [
                          Icon(
                            Icons.account_balance_outlined,
                            size: 12.sp,
                            color: AppColors.primary,
                          ),
                          SizedBox(width: 4.w),
                          Expanded(
                            child: Text(
                              listing.displayBankName,
                              style: TextStyle(
                                fontFamily: 'Montserrat',
                                fontSize: 12.sp,
                                fontWeight: FontWeight.w600,
                                color: AppColors.primary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  // Where it is: yard, city, state
                  if (listing.placeLine.isNotEmpty)
                    Padding(
                      padding: EdgeInsets.only(bottom: AppSpacing.xs),
                      child: Row(
                        children: [
                          Icon(
                            Icons.location_on_outlined,
                            size: 12.sp,
                            color: AppColors.grey500,
                          ),
                          SizedBox(width: 4.w),
                          Expanded(
                            child: Text(
                              listing.placeLine,
                              style: TextStyle(
                                fontFamily: 'Montserrat',
                                fontSize: 11.sp,
                                color: AppColors.grey600,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  // Chips — year + price
                  Row(
                    children: [
                      if (listing.yearOfManufacturing > 0)
                        _chip(
                          Icons.calendar_today_outlined,
                          '${listing.yearOfManufacturing}',
                        ),
                      const Spacer(),
                      if (listing.price > 0)
                        TourAnchor(
                          id: 'appr_list_price',
                          child: Text(
                            '₹${_formatPrice(listing.price)}',
                            style: TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: 13.sp,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                    ],
                  ),
                  SizedBox(height: AppSpacing.sm),
                  // View Details button
                  Align(
                    alignment: Alignment.centerRight,
                    child: TourAnchor(
                      id: 'appr_list_details',
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 14.w,
                          vertical: 7.h,
                        ),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [
                              AppColors.ctaGradientStart,
                              AppColors.ctaGradientEnd,
                            ],
                          ),
                          borderRadius: BorderRadius.circular(20.r),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.primary.withValues(alpha: 0.3),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Text(
                          context.l10n.knowMore,
                          style: TextStyle(
                            fontFamily: 'Montserrat',
                            fontSize: 12.sp,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(IconData icon, String text) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 12, color: AppColors.grey500),
      SizedBox(width: 3.w),
      Flexible(
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: 'Montserrat',
            fontSize: 11.sp,
            color: AppColors.grey600,
          ),
        ),
      ),
    ],
  );

  String _formatPrice(double price) {
    if (price == 0) return '0';
    final s = price.toInt().toString();
    final buffer = StringBuffer();
    int count = 0;
    for (int i = s.length - 1; i >= 0; i--) {
      if (count > 0 && count % 3 == 0) buffer.write(',');
      buffer.write(s[i]);
      count++;
    }
    return buffer.toString().split('').reversed.join('');
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Shimmer Card Skeleton — mirrors the actual _VehicleListingCard layout
// ─────────────────────────────────────────────────────────────────────────────

class _ShimmerCard extends StatelessWidget {
  const _ShimmerCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.grey200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: AppShimmer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Image ────────────────────────────────────────────
            ClipRRect(
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(AppRadius.lg),
                topRight: Radius.circular(AppRadius.lg),
              ),
              child: SkeletonBox(
                width: double.infinity,
                height: 180.h,
                radius: 0,
              ),
            ),
            // ── Details ──────────────────────────────────────────
            Padding(
              padding: EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Title (registration number)
                  SkeletonBox(width: 140.w, height: 16.h),
                  SizedBox(height: AppSpacing.xs),
                  // Description subtitle
                  SkeletonBox(width: 200.w, height: 12.h),
                  SizedBox(height: AppSpacing.xs),
                  // Year + location chips … price
                  Row(
                    children: [
                      SkeletonBox(width: 48.w, height: 12.h, radius: 4),
                      SizedBox(width: AppSpacing.sm),
                      SkeletonBox(width: 80.w, height: 12.h, radius: 4),
                      const Spacer(),
                      SkeletonBox(width: 72.w, height: 14.h),
                    ],
                  ),
                  SizedBox(height: AppSpacing.sm),
                  // Know more button
                  Align(
                    alignment: Alignment.centerRight,
                    child: SkeletonBox(width: 96.w, height: 30.h, radius: 20),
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
// Ad interleaving helpers
// ─────────────────────────────────────────────────────────────────────────────

int _apprAdCount(ApprovedVehicleController ctrl) {
  if (ctrl.apprVehicleFeedAds.isEmpty) return 0;
  final n = ctrl.apprVehicleFeedAds.first.insertEveryN;
  if (n <= 0) return 0;
  return ctrl.listings.length ~/ n;
}

dynamic _resolveApprItem(int flatIndex, ApprovedVehicleController ctrl) {
  if (ctrl.apprVehicleFeedAds.isEmpty) return ctrl.listings[flatIndex];
  final n = ctrl.apprVehicleFeedAds.first.insertEveryN;
  if (n <= 0) return ctrl.listings[flatIndex];

  // Every (n+1) slots: n vehicles then 1 ad
  final slot = flatIndex % (n + 1);
  if (slot == n) {
    final adSlotIndex = flatIndex ~/ (n + 1);
    return ctrl.apprVehicleFeedAds[adSlotIndex %
        ctrl.apprVehicleFeedAds.length];
  }

  final adsInserted = flatIndex ~/ (n + 1);
  final vehicleIndex = flatIndex - adsInserted;
  if (vehicleIndex >= ctrl.listings.length) {
    return ctrl.apprVehicleFeedAds[0];
  }
  return ctrl.listings[vehicleIndex];
}

// ─────────────────────────────────────────────────────────────────────────────
// Approved Vehicles Ad Banner
// ─────────────────────────────────────────────────────────────────────────────

class _ApprAdBanner extends StatelessWidget {
  final ListingAd ad;
  const _ApprAdBanner({required this.ad});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () async {
        // Call-back (CRM lead) ads and the Rewards tab are handled centrally.
        if (await AdTapActions.handle(
          adId: ad.id,
          redirectType: ad.redirectType,
          redirectValue: ad.redirectValue,
          surface: ad.surface,
        )) {
          return;
        }
        if (ad.isInternal) {
          final route = _resolveRoute(ad.redirectValue);
          if (route != null) Get.toNamed(route);
        } else {
          final uri = Uri.tryParse(ad.redirectValue);
          if (uri != null && await canLaunchUrl(uri)) {
            launchUrl(uri, mode: LaunchMode.externalApplication);
          }
        }
      },
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: ad.bannerImageUrl.isNotEmpty
            ? Image.network(
                ad.bannerImageUrl,
                width: double.infinity,
                height: 160.h,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              )
            : const SizedBox.shrink(),
      ),
    );
  }

  String? _resolveRoute(String value) {
    switch (value) {
      case 'AppRoutes.auctionListings':
        return AppRoutes.auctionListings;
      case 'AppRoutes.auctionType':
        return AppRoutes.auctionType;
      case 'AppRoutes.buySellHome':
        return AppRoutes.buySellHome;
      case 'AppRoutes.spareFms':
        return AppRoutes.spareFms;
      case 'AppRoutes.insuranceFinance':
        return AppRoutes.insuranceFinance;
      default:
        if (value.startsWith('/')) return value;
        return null;
    }
  }
}
