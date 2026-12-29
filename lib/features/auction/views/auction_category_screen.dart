import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/design_system/loaders/app_shimmer.dart';
import '../../../core/design_system/templates/app_layout.dart';
import '../../../core/design_system/tokens/app_spacing.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../app_tour/screen_tour.dart';
import '../controllers/auction_category_controller.dart';

class AuctionCategoryScreen extends StatelessWidget {
  /// Set for the salvage categories: its controller is registered under this tag.
  final String? tag;
  const AuctionCategoryScreen({super.key, this.tag});

  static const salvageTag = 'salvage';

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<AuctionCategoryController>(tag: tag);

    return AppLayout(
      title: ctrl.salvage
          ? context.l10n.insuranceSalvageAuction
          : context.l10n.auctionZone,
      subtitle: context.l10n.chooseAnyOne,
      bodyColor: const Color(0xFFF5F5F5),
      body: TourScope(
        tourId: 'auction_category',
        spots: (context) => [
          TourSpot(
            'aucCatCard',
            context.l10n.tourAucCatCardTitle,
            context.l10n.tourAucCatCardBody,
          ),
          TourSpot(
            'aucCatLive',
            context.l10n.tourAucCatLiveTitle,
            context.l10n.tourAucCatLiveBody,
          ),
          TourSpot(
            'aucCatSoon',
            context.l10n.tourAucCatSoonTitle,
            context.l10n.tourAucCatSoonBody,
          ),
        ],
        child: Obx(() {
          if (ctrl.isLoadingCategories.value && ctrl.categories.isEmpty) {
            return _ShimmerList();
          }
          if (ctrl.categoriesError.value.isNotEmpty &&
              ctrl.categories.isEmpty) {
            return _ErrorState(
              message: ctrl.categoriesError.value,
              onRetry: () => ctrl.fetchCategories(isRefresh: true),
            );
          }
          if (ctrl.categories.isEmpty) {
            return _EmptyState(
              onRetry: () => ctrl.fetchCategories(isRefresh: true),
            );
          }
          return RefreshIndicator(
            color: AppColors.primary,
            onRefresh: () => ctrl.fetchCategories(isRefresh: true),
            child: ListView.separated(
              padding: EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.md,
              ),
              itemCount: ctrl.categories.length,
              separatorBuilder: (_, __) => SizedBox(height: 8.h),
              itemBuilder: (context, index) {
                final category = ctrl.categories[index];
                final imageOnLeft = index % 2 == 0;
                return TourAnchor(
                  id: 'aucCatCard',
                  child: _CategoryCard(
                    category: category,
                    imageOnLeft: imageOnLeft,
                    onTap: () => ctrl.onCategoryTapped(category),
                  ),
                );
              },
            ),
          );
        }),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Category Card — white card, alternating image side
// ─────────────────────────────────────────────────────────────────────────────

class _CategoryCard extends StatelessWidget {
  final AuctionLiveCategory category;
  final bool imageOnLeft;
  final VoidCallback onTap;

  const _CategoryCard({
    required this.category,
    required this.imageOnLeft,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final image = _VehicleImage(iconUrl: category.iconUrl);
    final info = _CardInfo(
      category: category,
      onTap: onTap,
      imageOnLeft: imageOnLeft,
    );

    return GestureDetector(
      onTap: category.isLive ? onTap : null,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16.r),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.07),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.only(left: 12.0, right: 12),
          child: Row(
            children: imageOnLeft
                ? [image, Expanded(child: info)]
                : [Expanded(child: info), image],
          ),
        ),
      ),
    );
  }
}

// ─── Vehicle image panel ─────────────────────────────────────────────────────

class _VehicleImage extends StatelessWidget {
  final String? iconUrl;
  const _VehicleImage({required this.iconUrl});

  @override
  Widget build(BuildContext context) {
    final url = iconUrl;
    return SizedBox(
      width: 130.w,
      child: (url != null && url.isNotEmpty)
          ? Image.network(
              url,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => _placeholder(),
              loadingBuilder: (_, child, progress) =>
                  progress == null ? child : _placeholder(),
            )
          : _placeholder(),
    );
  }

  Widget _placeholder() => Center(
    child: Icon(
      Icons.directions_car_outlined,
      size: 48.r,
      color: AppColors.grey300,
    ),
  );
}

// ─── Text / info panel ───────────────────────────────────────────────────────

class _CardInfo extends StatelessWidget {
  final AuctionLiveCategory category;
  final VoidCallback onTap;
  // When image is on the left, text aligns to the right edge (and vice-versa)
  final bool imageOnLeft;

  const _CardInfo({
    required this.category,
    required this.onTap,
    required this.imageOnLeft,
  });

  @override
  Widget build(BuildContext context) {
    // When image is left → text block hugs the right: crossAxis end, badge row reversed
    // When image is right → text block hugs the left: crossAxis start, badge row normal
    final crossAxis = imageOnLeft
        ? CrossAxisAlignment.end
        : CrossAxisAlignment.start;
    final textAlign = imageOnLeft ? TextAlign.right : TextAlign.left;
    final badgeRow = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        TourAnchor(
          id: category.isLive ? 'aucCatLive' : 'aucCatSoon',
          child: _StatusBadge(isLive: category.isLive),
        ),
        if (category.isLive) ...[
          SizedBox(width: 10.w),
          GestureDetector(
            onTap: onTap,
            child: Container(
              width: 28.r,
              height: 28.r,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    AppColors.ctaGradientStart,
                    AppColors.ctaGradientEnd,
                  ],
                ),
              ),
              child: Icon(
                Icons.arrow_forward_ios_rounded,
                color: Colors.white,
                size: 14.r,
              ),
            ),
          ),
        ],
      ],
    );

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
      child: Column(
        crossAxisAlignment: crossAxis,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            category.displayName,
            textAlign: textAlign,
            style: TextStyle(
              fontFamily: 'Montserrat',
              fontSize: 14.sp,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
              height: 1.2,
            ),
          ),
          SizedBox(height: 10.h),
          badgeRow,
        ],
      ),
    );
  }
}

// ─── Status badge ─────────────────────────────────────────────────────────────

class _StatusBadge extends StatelessWidget {
  final bool isLive;
  const _StatusBadge({required this.isLive});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 5.h),
      decoration: BoxDecoration(
        color: isLive
            ? const Color(0xFFE8F5E9) // light green
            : const Color(0xFFF5F0E0), // light beige
        borderRadius: BorderRadius.circular(20.r),
        border: Border.all(
          color: isLive ? const Color(0xFF4CAF50) : const Color(0xFFB8A060),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7.r,
            height: 7.r,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isLive ? const Color(0xFF4CAF50) : const Color(0xFFB8A060),
            ),
          ),
          SizedBox(width: 5.w),
          Flexible(
            child: Text(
              isLive ? context.l10n.liveTab : context.l10n.aucComingSoon,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 12.sp,
                fontWeight: FontWeight.w600,
                color: isLive
                    ? const Color(0xFF2E7D32)
                    : const Color(0xFF7A6030),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Loading skeleton — mirrors _CategoryCard (alternating image side, title,
// status badge + arrow) and the list padding/spacing
// ─────────────────────────────────────────────────────────────────────────────

class _ShimmerList extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return SkeletonList(
      count: 6,
      spacing: 8.h,
      padding: EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.md,
      ),
      itemBuilder: (_, index) =>
          _CategoryCardSkeleton(imageOnLeft: index % 2 == 0),
    );
  }
}

class _CategoryCardSkeleton extends StatelessWidget {
  final bool imageOnLeft;
  const _CategoryCardSkeleton({required this.imageOnLeft});

  @override
  Widget build(BuildContext context) {
    final image = Padding(
      padding: EdgeInsets.symmetric(vertical: 12.h),
      child: SkeletonBox(width: 130.w, height: 64.h, radius: 10),
    );
    final info = Padding(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
      child: Column(
        crossAxisAlignment: imageOnLeft
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          SkeletonBox(width: 120.w, height: 16.h),
          SizedBox(height: 10.h),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SkeletonBox(width: 74.w, height: 28.h, radius: 20),
              SizedBox(width: 10.w),
              SkeletonBox.circle(size: 28.r),
            ],
          ),
        ],
      ),
    );
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.07),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.only(left: 12.0, right: 12),
        child: AppShimmer(
          child: Row(
            children: imageOnLeft
                ? [image, Expanded(child: info)]
                : [Expanded(child: info), image],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Error state
// ─────────────────────────────────────────────────────────────────────────────

class _ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _ErrorState({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.error_outline_rounded,
              size: 48.r,
              color: AppColors.error,
            ),
            SizedBox(height: 12.h),
            Text(
              message,
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 14.sp,
                color: AppColors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 16.h),
            GestureDetector(
              onTap: onRetry,
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 10.h),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(8.r),
                ),
                child: Text(
                  context.l10n.retry,
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Empty state
// ─────────────────────────────────────────────────────────────────────────────

class _EmptyState extends StatelessWidget {
  final VoidCallback onRetry;
  const _EmptyState({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.category_outlined, size: 48.r, color: AppColors.grey400),
            SizedBox(height: 12.h),
            Text(
              context.l10n.noCategoriesAvailable,
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 14.sp,
                color: AppColors.textSecondary,
              ),
            ),
            SizedBox(height: 8.h),
            Text(
              context.l10n.pullDownToRefresh,
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 12.sp,
                color: AppColors.textDisabled,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
