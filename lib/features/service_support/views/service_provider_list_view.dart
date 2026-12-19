import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/design_system/atoms/custom_loader.dart';
import '../../../core/design_system/loaders/app_shimmer.dart';
import '../../../core/design_system/molecules/gradient_button.dart';
import '../../../core/design_system/templates/app_layout.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../routes/app_routes.dart';
import '../../../theme/app_fonts.dart';
import '../../buy_and_sell/domain/entities/paginated_buy_vehicles_response.dart';
import '../../partner/models/partner_models.dart';
import '../../partner/widgets/partner_cta_banner.dart';
import '../controllers/service_support_controller.dart';
import '../data/models/mechanic_model.dart';
import '../../../core/ads/ad_tap_actions.dart';

class ServiceProviderListView extends GetView<ServiceSupportController> {
  const ServiceProviderListView({super.key});

  @override
  Widget build(BuildContext context) {
    return AppLayout(
      title: context.l10n.serviceProviders,
      subtitle: context.l10n.findNearbyMechanics,
      showBack: true,
      body: Column(
        children: [
          const PartnerCtaBanner(
            presetRole: PartnerRole.mechanic,
            margin: EdgeInsets.fromLTRB(16, 8, 16, 0),
          ),
          // ── Search Bar ─────────────────────────────────────────

          // ── Count Badge ────────────────────────────────────────
          Obx(
            () => controller.totalCount.value > 0
                ? Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: 16.w,
                      vertical: 8.h,
                    ),
                    child: Row(
                      children: [
                        Flexible(
                          child: Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: 12.w,
                              vertical: 6.h,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(20.r),
                            ),
                            child: Text(
                              context.l10n.providersFound(
                                controller.totalCount.value.toString(),
                              ),
                              style: AppFonts.bodySmall.copyWith(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),

          // ── Body ───────────────────────────────────────────────
          Expanded(
            child: Obx(() {
              // Loading shimmer
              if (controller.isLoading.value) {
                return _buildShimmerList();
              }

              // Empty state
              if (controller.hasAttemptedLoad.value &&
                  controller.mechanics.isEmpty) {
                return _buildEmptyState();
              }

              // Before load — show shimmer
              if (!controller.hasAttemptedLoad.value) {
                return _buildShimmerList();
              }

              // Filtered mechanics
              final query = controller.searchQuery.value.toLowerCase();
              final filtered = query.isEmpty
                  ? controller.mechanics
                  : controller.mechanics
                        .where(
                          (m) =>
                              m.mechanicName.toLowerCase().contains(query) ||
                              m.garageName.toLowerCase().contains(query) ||
                              m.state.toLowerCase().contains(query),
                        )
                        .toList();

              if (filtered.isEmpty && query.isNotEmpty) {
                return _buildNoResultsState();
              }

              return RefreshIndicator(
                onRefresh: () => controller.refreshMechanics(),
                color: AppColors.primary,
                child: ListView.builder(
                  padding: EdgeInsets.symmetric(
                    horizontal: 16.w,
                    vertical: 12.h,
                  ),
                  itemCount:
                      filtered.length +
                      (query.isEmpty ? _mechAdCount(controller) : 0) +
                      (controller.hasMore.value ? 1 : 0),
                  itemBuilder: (context, index) {
                    final totalItems =
                        filtered.length +
                        (query.isEmpty ? _mechAdCount(controller) : 0);
                    if (index >= totalItems) {
                      return Obx(
                        () => controller.isLoadingMore.value
                            ? Padding(
                                padding: EdgeInsets.all(24.r),
                                child: const CustomLoader(),
                              )
                            : Padding(
                                padding: EdgeInsets.symmetric(vertical: 16.h),
                                child: GradientButton.filled(
                                  text: context.l10n.loadMore,
                                  onPressed: () =>
                                      controller.loadMoreMechanics(),
                                  height: 48.h,
                                  fontSize: 16.sp,
                                ),
                              ),
                      );
                    }
                    // No ads when search is active — use filtered directly
                    if (query.isNotEmpty) {
                      return _buildMechanicCard(context, filtered[index]);
                    }
                    final resolved = _resolveMechItem(index, controller);
                    if (resolved is ListingAd) {
                      return Padding(
                        padding: EdgeInsets.only(bottom: 16.h),
                        child: _MechanicAdBanner(ad: resolved),
                      );
                    }
                    return _buildMechanicCard(context, resolved as Mechanic);
                  },
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════
  //  MECHANIC CARD
  // ══════════════════════════════════════════════════════════════════

  Widget _buildMechanicCard(BuildContext context, Mechanic mechanic) {
    return Container(
      margin: EdgeInsets.only(bottom: 16.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20.r),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.08),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          // Top section with primary info
          Container(
            padding: EdgeInsets.all(16.r),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppColors.primary.withValues(alpha: 0.05),
                  AppColors.primaryLight.withValues(alpha: 0.02),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(20.r),
                topRight: Radius.circular(20.r),
              ),
            ),
            child: Row(
              children: [
                // Avatar
                Container(
                  width: 56.w,
                  height: 56.h,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AppColors.primary, AppColors.primaryLight],
                    ),
                    borderRadius: BorderRadius.circular(16.r),
                  ),
                  child: Center(
                    child: Text(
                      mechanic.mechanicName.isNotEmpty
                          ? mechanic.mechanicName[0].toUpperCase()
                          : 'M',
                      style: AppFonts.headlineSmall.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                SizedBox(width: 14.w),

                // Name & garage
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        mechanic.mechanicName,
                        style: AppFonts.titleMedium.copyWith(
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      SizedBox(height: 2.h),
                      Text(
                        mechanic.garageName,
                        style: AppFonts.bodyMedium.copyWith(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (mechanic.description.isNotEmpty) ...[
                        SizedBox(height: 2.h),
                        Text(
                          mechanic.description,
                          style: AppFonts.bodySmall.copyWith(
                            color: AppColors.textSecondary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Details section
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.w),
            child: Column(
              children: [
                SizedBox(height: 12.h),

                // Address
                if (mechanic.fullAddress.isNotEmpty)
                  _buildInfoRow(
                    Icons.location_on_outlined,
                    AppColors.warning,
                    mechanic.fullAddress,
                  ),

                SizedBox(height: 10.h),

                // Rating & Distance row
                Row(
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 10.w,
                        runSpacing: 8.h,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          // Star rating — show individual stars
                          if (mechanic.rating > 0) ...[
                            Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: 8.w,
                                vertical: 6.h,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.amber.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(8.r),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  ...List.generate(5, (i) {
                                    if (i < mechanic.rating.floor()) {
                                      return Icon(
                                        Icons.star_rounded,
                                        size: 16.sp,
                                        color: Colors.amber,
                                      );
                                    } else if (i < mechanic.rating) {
                                      return Icon(
                                        Icons.star_half_rounded,
                                        size: 16.sp,
                                        color: Colors.amber,
                                      );
                                    } else {
                                      return Icon(
                                        Icons.star_border_rounded,
                                        size: 16.sp,
                                        color: Colors.amber.shade300,
                                      );
                                    }
                                  }),
                                  SizedBox(width: 4.w),
                                  Text(
                                    mechanic.starRating,
                                    style: AppFonts.bodySmall.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: Colors.amber.shade800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],

                          // Distance
                          if (mechanic.distanceKm > 0)
                            Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: 10.w,
                                vertical: 6.h,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.info.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(8.r),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.near_me_rounded,
                                    size: 16.sp,
                                    color: AppColors.info,
                                  ),
                                  SizedBox(width: 4.w),
                                  Text(
                                    appL10n.inspDistanceKm(
                                      mechanic.distanceKm.toStringAsFixed(1),
                                    ),
                                    style: AppFonts.bodyMedium.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.info,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                    SizedBox(width: 8.w),

                    // Priority badge
                    if (mechanic.priority.isNotEmpty)
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 10.w,
                          vertical: 4.h,
                        ),
                        decoration: BoxDecoration(
                          color: _getPriorityColor(
                            mechanic.priority,
                          ).withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8.r),
                        ),
                        child: Text(
                          mechanic.priority.toUpperCase(),
                          style: AppFonts.bodySmall.copyWith(
                            fontWeight: FontWeight.bold,
                            color: _getPriorityColor(mechanic.priority),
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                  ],
                ),

                SizedBox(height: 12.h),
              ],
            ),
          ),

          // Divider
          Divider(height: 1, color: AppColors.divider.withValues(alpha: 0.3)),

          // Action button
          Padding(
            padding: EdgeInsets.all(12.r),
            child: Obx(() {
              // Watch mechanics list so card rebuilds after silent refresh
              controller.mechanics.length;
              final hasPhone = mechanic.hasValidMobile;
              return hasPhone
                  ? _buildCallButton(mechanic)
                  : _buildSubscribeButton(mechanic);
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, Color color, String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18.sp, color: color),
        SizedBox(width: 8.w),
        Expanded(
          child: Text(
            text,
            style: AppFonts.bodyMedium.copyWith(
              color: AppColors.textSecondary,
              height: 1.4,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _buildCallButton(Mechanic mechanic) {
    return Center(
      child: GradientButton.filled(
        text: mechanic.mobileNumber,
        onPressed: () => _makeDirectCall(mechanic),
        width: 180.w,
        height: 38.h,
      ),
    );
  }

  Widget _buildSubscribeButton(Mechanic mechanic) {
    return Center(
      child: GradientButton.filled(
        text: appL10n.subscribeToCAll,
        onPressed: () => controller.contactMechanic(mechanic),
        width: 180.w,
        height: 38.h,
        backgroundColor: AppColors.warning,
      ),
    );
  }

  Future<void> _makeDirectCall(Mechanic mechanic) async {
    final Uri url = Uri.parse('tel:${mechanic.mobileNumber}');
    if (await canLaunchUrl(url)) {
      await launchUrl(url);
    } else {
      Get.snackbar(
        appL10n.inspError,
        appL10n.couldNotLaunchDialer,
        snackPosition: SnackPosition.TOP,
        backgroundColor: AppColors.error,
        colorText: Colors.white,
        duration: const Duration(seconds: 4),
      );
    }
  }

  Color _getPriorityColor(String priority) {
    switch (priority.toLowerCase()) {
      case 'high':
        return AppColors.error;
      case 'medium':
        return AppColors.warning;
      default:
        return AppColors.success;
    }
  }

  // ══════════════════════════════════════════════════════════════════
  //  SHIMMER
  // ══════════════════════════════════════════════════════════════════

  Widget _buildShimmerList() {
    return SkeletonList(
      count: 4,
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
      spacing: 0,
      itemBuilder: (_, __) => const _MechanicCardSkeleton(),
    );
  }

  // ══════════════════════════════════════════════════════════════════
  //  EMPTY / NO RESULTS
  // ══════════════════════════════════════════════════════════════════

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(32.r),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 100.w,
              height: 100.h,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.build_circle_outlined,
                size: 50.sp,
                color: AppColors.primary,
              ),
            ),
            SizedBox(height: 24.h),
            Text(
              appL10n.noMechanicsFound,
              style: AppFonts.titleLarge.copyWith(fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 8.h),
            Text(
              appL10n.inspNoServiceProvidersTryAgain,
              style: AppFonts.bodyMedium.copyWith(
                color: AppColors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 24.h),
            GradientButton.filled(
              text: appL10n.tryAgain,
              onPressed: () => controller.refreshMechanics(),
              width: 140.w,
              height: 36.h,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNoResultsState() {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(32.r),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.search_off_rounded,
              size: 64.sp,
              color: AppColors.textSecondary.withValues(alpha: 0.4),
            ),
            SizedBox(height: 16.h),
            Text(
              appL10n.noResultsFound,
              style: AppFonts.titleMedium.copyWith(fontWeight: FontWeight.w600),
            ),
            SizedBox(height: 8.h),
            Text(
              appL10n.tryDifferentSearch,
              style: AppFonts.bodyMedium.copyWith(
                color: AppColors.textSecondary,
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

int _mechAdCount(ServiceSupportController ctrl) {
  if (ctrl.mechanicFeedAds.isEmpty) return 0;
  final n = ctrl.mechanicFeedAds.first.insertEveryN;
  if (n <= 0) return 0;
  return ctrl.mechanics.length ~/ n;
}

dynamic _resolveMechItem(int flatIndex, ServiceSupportController ctrl) {
  if (ctrl.mechanicFeedAds.isEmpty) return ctrl.mechanics[flatIndex];
  final n = ctrl.mechanicFeedAds.first.insertEveryN;
  if (n <= 0) return ctrl.mechanics[flatIndex];

  // Every (n+1) slots: n mechanics then 1 ad
  final slot = flatIndex % (n + 1);
  if (slot == n) {
    final adSlotIndex = flatIndex ~/ (n + 1);
    return ctrl.mechanicFeedAds[adSlotIndex % ctrl.mechanicFeedAds.length];
  }

  final adsInserted = flatIndex ~/ (n + 1);
  final mechIndex = flatIndex - adsInserted;
  if (mechIndex >= ctrl.mechanics.length) return ctrl.mechanicFeedAds[0];
  return ctrl.mechanics[mechIndex];
}

// ─────────────────────────────────────────────────────────────────────────────
// Mechanic Ad Banner
// ─────────────────────────────────────────────────────────────────────────────

/// Loading placeholder shaped like the mechanic card: tinted header with
/// avatar + name/garage/description, address, rating/distance chips with a
/// priority badge, divider and the centred call button.
class _MechanicCardSkeleton extends StatelessWidget {
  const _MechanicCardSkeleton();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.only(bottom: 16.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20.r),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.08),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: EdgeInsets.all(16.r),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppColors.primary.withValues(alpha: 0.05),
                  AppColors.primaryLight.withValues(alpha: 0.02),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(20.r),
                topRight: Radius.circular(20.r),
              ),
            ),
            child: AppShimmer(
              child: Row(
                children: [
                  SkeletonBox(width: 56.w, height: 56.h, radius: 16),
                  SizedBox(width: 14.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SkeletonBox(width: 150.w, height: 16.h),
                        SizedBox(height: 6.h),
                        SkeletonBox(width: 120.w, height: 13.h),
                        SizedBox(height: 6.h),
                        SkeletonBox(width: 170.w, height: 11.h),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.w),
            child: AppShimmer(
              child: Column(
                children: [
                  SizedBox(height: 12.h),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonBox(width: 18.r, height: 18.r, radius: 9),
                      SizedBox(width: 8.w),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SkeletonBox(height: 12.h),
                            SizedBox(height: 6.h),
                            SkeletonBox(width: 160.w, height: 12.h),
                          ],
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 10.h),
                  Row(
                    children: [
                      SkeletonBox(width: 120.w, height: 28.h, radius: 8),
                      SizedBox(width: 10.w),
                      SkeletonBox(width: 70.w, height: 28.h, radius: 8),
                      const Spacer(),
                      SkeletonBox(width: 56.w, height: 22.h, radius: 8),
                    ],
                  ),
                  SizedBox(height: 12.h),
                ],
              ),
            ),
          ),
          Divider(height: 1, color: AppColors.divider.withValues(alpha: 0.3)),
          Padding(
            padding: EdgeInsets.all(12.r),
            child: AppShimmer(
              child: Center(
                child: SkeletonBox(width: 180.w, height: 38.h, radius: 19),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MechanicAdBanner extends StatelessWidget {
  final ListingAd ad;
  const _MechanicAdBanner({required this.ad});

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
