import '../../../core/design_system/organisms/app_bottom_nav_bar.dart';
import '../../main_shell/controllers/main_shell_controller.dart';
import '../../../core/utils/marquee_math.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/constants/app_assets.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/design_system/molecules/custom_search_bar.dart';
import '../../../core/design_system/molecules/retrying_network_image.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/storage/secure_storage_service.dart';
import '../../../core/storage/storage_keys.dart';
import '../../../routes/app_routes.dart';
import '../../../features/buy_and_sell/domain/entities/vehicle_category_entity.dart';
import '../../../features/auction/models/auction_listing.dart';
import '../../notifications/controllers/notification_controller.dart';
import '../data/models/dashboard_model.dart'
    show SparePartDashboard, DashboardAdvertisement;
import '../../../features/subscription/models/user_subscription.dart';
import '../../../features/subscription/services/subscription_guard_service.dart';
import '../controllers/home_controller.dart';
import '../../app_tour/home_tour.dart';
import '../../festive/festive_card.dart';
import '../../festive/festive_decor.dart';
import '../../festive/festive_fall.dart';
import '../../festive/festive_service.dart';
import '../../festive/festive_video.dart';
import '../../flash_ad/flash_ad.dart';
import '../data/models/dashboard_model.dart';
import '../../categories/controllers/categories_controller.dart';
import '../../categories/models/category_item.dart';
import '../../../core/ads/ad_tap_actions.dart';
import '../../vehicle_reports/models/vehicle_report_models.dart';
import '../../vehicle_reports/widgets/vehicle_report_posters.dart';

/// Gate for any auction navigation from the home screen.
/// Checks SUBT001 — if not active, redirects to the subscription screen.
Future<void> _openAuction({
  Map<String, dynamic>? arguments,
  String route = AppRoutes.auctionListings,
}) async {
  // The Auction Zone itself always opens: without a plan its modules show locked and offer the plans there.
  if (route == AppRoutes.auctionType) {
    Get.toNamed(route, arguments: arguments);
    return;
  }
  final guard = SubscriptionGuardService.to;
  await guard.ensureLoaded(forceRefresh: false);

  final hasAccess = guard.hasActiveSubscription(SubscriptionTypeCode.auction);

  if (hasAccess) {
    Get.toNamed(route, arguments: arguments);
    return;
  }

  Get.toNamed(
    AppRoutes.subscription,
    arguments: {
      'subscription_source': SubscriptionTypeCode.auction,
      'title': appL10n.coreChooseSubscriptionPlan,
      'subtitle': appL10n.coreChooseSubscriptionPlanAuctionSubtitle,
    },
  );
}

class HomeScreen extends GetView<HomeController> {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: AppColors.white,
        body: FestiveBackdrop(
          child: SafeArea(
            child: Obx(
              () => FestiveFall(
                effect: FestiveService.to.theme.value?.effect,
                child: Obx(() {
                  if (controller.isLoading.value) {
                    return const _DashboardShimmer();
                  }
                  if (controller.hasError.value) {
                    return _ErrorState(
                      message: controller.errorMessage.value,
                      onRetry: controller.fetchDashboard,
                    );
                  }
                  final data = controller.dashboardData.value;
                  if (data == null) {
                    return _ErrorState(
                      message: context.l10n.coreNoDataAvailable,
                      onRetry: controller.fetchDashboard,
                    );
                  }
                  // First-run guided tour (no-op once seen).
                  WidgetsBinding.instance.addPostFrameCallback(
                    (_) => HomeTour.maybeStart(context),
                  );
                  // Full-screen flash ad from the admin panel, once a day.
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (context.mounted) {
                      FlashAd.maybeShow(context, onOpen: _openFlashAd);
                    }
                  });
                  return RefreshIndicator(
                    color: AppColors.primary,
                    onRefresh: controller.fetchDashboard,
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: BouncingScrollPhysics(),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // ── Header ──────────────────────────────────
                          const _HomeHeader(),
                          SizedBox(height: 16.h),
                          const FestiveVideo(),
                          // ── Live Auction Carousel ────────────────────
                          KeyedSubtree(
                            key: HomeTourKeys.liveAuctions,
                            child: _LiveAuctionCarousel(
                              auctions: data.liveAuctions,
                            ),
                          ),
                          SizedBox(height: 24.h),
                          // ── Service Categories (static, 3-col) ───────
                          _HomeCategoriesGrid(),
                          SizedBox(height: 24.h),
                          // ── RC details poster ────────────────────────
                          const VehicleReportPoster(type: VehicleReportType.rc),
                          SizedBox(height: 24.h),
                          // ── Ad after categories ───────────────────────
                          if (data.adAfter('live_auctions') != null) ...[
                            _AdBanner(ad: data.adAfter('live_auctions')!),
                            SizedBox(height: 24.h),
                          ],
                          // ── Most Bought Categories ───────────────────
                          if (data.mostBoughtCategories.isNotEmpty) ...[
                            _SectionHeader(
                              title: context.l10n.mostBoughtVehicles,
                              onViewAll: () =>
                                  Get.toNamed(AppRoutes.buySellHome),
                            ),
                            SizedBox(height: 12.h),
                            _MostBoughtCategoriesGrid(
                              categories: data.mostBoughtCategories,
                            ),
                            SizedBox(height: 24.h),
                          ],
                          // ── Ad after most_bought_categories ──────────
                          if (data.adAfter('most_bought_categories') !=
                              null) ...[
                            _AdBanner(
                              ad: data.adAfter('most_bought_categories')!,
                            ),
                            SizedBox(height: 12.h),
                          ],
                          // ── Inspection Banner ────────────────────────
                          _InspectionBanner(),
                          SizedBox(height: 12.h),
                          // ── FMS Items ────────────────────────────────
                          if (data.sparesFms.isNotEmpty) ...[
                            _SectionHeader(
                              title: context.l10n.fmsItems,
                              onViewAll: () => Get.toNamed(AppRoutes.spareFms),
                            ),
                            SizedBox(height: 12.h),
                            _FmsItemsGrid(spares: data.sparesFms),
                            SizedBox(height: 12.h),
                          ],
                          // ── Ad after spares_fms ──────────────────────
                          if (data.adAfter('spares_fms') != null) ...[
                            _AdBanner(ad: data.adAfter('spares_fms')!),
                            SizedBox(height: 12.h),
                          ],
                          // ── Insurance Banner ─────────────────────────
                          _InsuranceBanner(),
                          SizedBox(height: 8.h),
                          // ── Spare Support Near You ───────────────────
                          _SectionHeader(
                            title: context.l10n.spareSupportNearYou,
                          ),
                          SizedBox(height: 12.h),
                          _SpareSupportSection(),
                          SizedBox(height: 28.h),
                          // ── E-challan poster ─────────────────────────
                          const VehicleReportPoster(
                            type: VehicleReportType.challan,
                          ),
                          SizedBox(height: 28.h),
                          // ── Mechanics Near You ───────────────────────
                          _SectionHeader(
                            title: context.l10n.mechanicsNearYou,
                            onViewAll: () =>
                                Get.toNamed(AppRoutes.serviceSupport),
                          ),
                          SizedBox(height: 12.h),
                          _MechanicsMarquee(),
                          SizedBox(height: 32.h),
                        ],
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Header
// ─────────────────────────────────────────────────────────────────────────────

class _HomeHeader extends StatelessWidget {
  const _HomeHeader();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 12.h),
      decoration: BoxDecoration(
        // boxShadow: [
        //   BoxShadow(
        //     color: Colors.black.withValues(alpha: 0.05),
        //     blurRadius: 4,
        //     offset: const Offset(0, 2),
        //   ),
        // ],
      ),
      child: GetX<HomeController>(
        builder: (ctrl) {
          final label = ctrl.locationLabel.value;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Row 1: location only ─────────────────────────
              GestureDetector(
                onTap: () => ctrl.refreshLocation(),
                child: Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.location_on_rounded,
                        color: AppColors.primary,
                        size: 18.r,
                      ),
                      SizedBox(width: 4.w),
                      Flexible(
                        child: Text(
                          label.isNotEmpty ? label : context.l10n.coreLocating,
                          style: TextStyle(
                            fontFamily: 'Montserrat',
                            fontSize: 13.sp,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: 10.h),
              // ── Row 2: profile + search bar + notification + support ──
              Row(
                children: [
                  // Profile avatar
                  GestureDetector(
                    // The Profile tab, not a pushed copy of the screen: a pushed
                    // route has no bottom bar.
                    onTap: () {
                      if (Get.isRegistered<MainShellController>()) {
                        Get.find<MainShellController>().onTabTapped(
                          BottomNavTab.settings.index,
                        );
                      } else {
                        Get.toNamed(AppRoutes.profile);
                      }
                    },
                    child: FestiveHat(
                      size: 40.r,
                      child: Image.asset(
                        AppAssets.dashboardProfileAvatar,
                        width: 40.r,
                        height: 40.r,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  SizedBox(width: 10.w),
                  // Search bar — _VehicleSearchBar style, taps → search screen
                  Expanded(
                    child: GestureDetector(
                      key: HomeTourKeys.search,
                      onTap: () => Get.toNamed(AppRoutes.search),
                      child: AbsorbPointer(
                        child: CustomSearchBar(
                          enabled: false,
                          hint: context.l10n.searchByServiceVehicle,
                          showGradientBorder: true,
                          alwaysShowGradientBorder: true,
                          borderRadius: 12,
                          height: 40,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: 10.w),
                  // Notification icon with unread badge
                  GestureDetector(
                    key: HomeTourKeys.notifications,
                    onTap: () => Get.toNamed(AppRoutes.notifications),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        SvgPicture.asset(
                          AppAssets.iconNotification,
                          width: 26.r,
                          height: 26.r,
                        ),
                        // Badge — shown only when unread count > 0
                        if (Get.isRegistered<NotificationController>())
                          Obx(() {
                            final count = Get.find<NotificationController>()
                                .unreadCount
                                .value;
                            if (count == 0) return const SizedBox.shrink();
                            return Positioned(
                              top: -4.h,
                              right: -4.w,
                              child: Container(
                                padding: EdgeInsets.all(3.r),
                                decoration: const BoxDecoration(
                                  color: AppColors.primary,
                                  shape: BoxShape.circle,
                                ),
                                constraints: BoxConstraints(
                                  minWidth: 16.r,
                                  minHeight: 16.r,
                                ),
                                child: Text(
                                  count > 99 ? '99+' : '$count',
                                  style: TextStyle(
                                    fontFamily: 'Montserrat',
                                    fontSize: 8.sp,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            );
                          }),
                      ],
                    ),
                  ),
                  SizedBox(width: 10.w),
                  // Customer care / support icon
                  GestureDetector(
                    onTap: () async {
                      final uri = Uri(
                        scheme: 'tel',
                        path: '+91${AppStrings.phoneNumber}',
                      );
                      if (await canLaunchUrl(uri)) launchUrl(uri);
                    },
                    child: Image.asset(
                      AppAssets.customerCare,
                      width: 28.r,
                      height: 28.r,
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Section Header
// ─────────────────────────────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  final String title;
  final VoidCallback? onViewAll;
  const _SectionHeader({required this.title, this.onViewAll});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 16.w),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 16.sp,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          if (onViewAll != null)
            GestureDetector(
              onTap: onViewAll,
              child: Text(
                context.l10n.viewAll,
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
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Live Auction Carousel
// ─────────────────────────────────────────────────────────────────────────────

class _LiveAuctionCarousel extends StatefulWidget {
  final List<AuctionListing> auctions;
  const _LiveAuctionCarousel({required this.auctions});

  @override
  State<_LiveAuctionCarousel> createState() => _LiveAuctionCarouselState();
}

class _LiveAuctionCarouselState extends State<_LiveAuctionCarousel> {
  final PageController _pageCtrl = PageController();
  int _currentPage = 0;
  Timer? _autoSlideTimer;
  Timer? _endCheckTimer;

  /// Auctions still running. An auction's card disappears as soon as its end
  /// time passes (checked every 30 s, like the countdown), without waiting
  /// for Home to reload.
  late List<AuctionListing> _live = _stillRunning();

  List<AuctionListing> _stillRunning() {
    final now = DateTime.now();
    return widget.auctions.where((a) => !a.hasEndedAt(now)).toList();
  }

  // When no auction is running we fall back to the promo poster images.
  bool get _showPosters => _live.isEmpty;
  List<String> get _posterPaths => AppAssets.promoPosterImages;
  int get _itemCount => _showPosters ? _posterPaths.length : _live.length;

  @override
  void initState() {
    super.initState();
    _startAutoSlide();
    _endCheckTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _refreshLive(),
    );
  }

  @override
  void didUpdateWidget(_LiveAuctionCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.auctions != widget.auctions) _refreshLive();
  }

  void _refreshLive() {
    if (!mounted) return;
    final live = _stillRunning();
    final changed =
        live.length != _live.length ||
        !live.every((a) => _live.any((b) => b.auctionId == a.auctionId));
    if (!changed) return;
    setState(() {
      _live = live;
      _currentPage = 0;
    });
    if (_pageCtrl.hasClients) _pageCtrl.jumpToPage(0);
    _startAutoSlide();
  }

  void _startAutoSlide() {
    _autoSlideTimer?.cancel();
    if (_itemCount <= 1) return;
    _autoSlideTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!mounted || !_pageCtrl.hasClients) return;
      final next = (_currentPage + 1) % _itemCount;
      _pageCtrl.animateToPage(
        next,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      );
    });
  }

  @override
  void dispose() {
    _autoSlideTimer?.cancel();
    _endCheckTimer?.cancel();
    _pageCtrl.dispose();
    super.dispose();
  }

  Widget _buildDots() {
    if (_itemCount <= 1) return const SizedBox.shrink();
    return Positioned(
      bottom: 10.h,
      left: 0,
      right: 0,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(
          _itemCount,
          (i) => AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            margin: EdgeInsets.symmetric(horizontal: 3.w),
            width: i == _currentPage ? 16.w : 6.w,
            height: 6.h,
            decoration: BoxDecoration(
              color: i == _currentPage
                  ? Colors.white
                  : Colors.white.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(3.r),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 160.h,
      child: Stack(
        children: [
          PageView.builder(
            controller: _pageCtrl,
            physics: _itemCount <= 1
                ? const NeverScrollableScrollPhysics()
                : const BouncingScrollPhysics(),
            onPageChanged: (i) => setState(() => _currentPage = i),
            itemCount: _itemCount,
            itemBuilder: (_, i) => _showPosters
                ? _PromoPostCard(imagePath: _posterPaths[i])
                : _AuctionBannerCard(auction: _live[i]),
          ),
          _buildDots(),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Promo Poster Card — shown when liveAuctions is empty
// ─────────────────────────────────────────────────────────────────────────────

class _PromoPostCard extends StatelessWidget {
  final String imagePath;
  const _PromoPostCard({required this.imagePath});

  @override
  Widget build(BuildContext context) {
    // Poster promotes the auction module: tapping applies the same SUBT001
    // rule as the auction cards (subscribed -> auction module, else plans).
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _openAuction(route: AppRoutes.auctionType),
      child: Container(
        margin: EdgeInsets.symmetric(horizontal: 16.w),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16.r),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.12),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16.r),
          child: Image.asset(
            imagePath,
            width: double.infinity,
            height: 160.h,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Container(
              color: AppColors.grey100,
              child: Center(
                child: Icon(
                  Icons.image_outlined,
                  size: 48.r,
                  color: AppColors.grey400,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Auction Banner Card (dark red gradient with bulldozer image)
// ─────────────────────────────────────────────────────────────────────────────

class _AuctionBannerCard extends StatelessWidget {
  final AuctionListing auction;
  const _AuctionBannerCard({required this.auction});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      // Open this auction's vehicles directly (same screen as a category
      // tap), not the All-bank auction list.
      // The vehicle list needs a vehicle type; without one keep the old screen.
      onTap: () => auction.listVehicleType.isEmpty
          ? _openAuction(arguments: {'auction': auction})
          : _openAuction(
              route: AppRoutes.vehicleListings,
              arguments: auction.vehicleListArguments(),
            ),
      child: Container(
        margin: EdgeInsets.symmetric(horizontal: 16.w),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8.r),
          color: const Color(0xFF6B0000),
          // boxShadow: [
          //   BoxShadow(
          //     color: const Color(0xFF8B1A1A).withValues(alpha: 0.45),
          //     blurRadius: 16,
          //     offset: const Offset(0, 6),
          //   ),
          // ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8.r),
          child: Stack(
            children: [
              // Radial glow background
              Positioned.fill(
                child: CustomPaint(painter: _RadialGlowPainter()),
              ),
              // Bulldozer — right side, fills height
              Positioned(
                right: -8.w,
                bottom: 0,
                top: 0,
                child: Image.network(
                  auction.dashboardImageUrl,
                  fit: BoxFit.contain,
                  width: 170.w,
                ),
              ),
              // Content — left side
              Padding(
                padding: EdgeInsets.fromLTRB(16.w, 10.h, 170.w, 10.h),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Live badge
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 10.w,
                        vertical: 4.h,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.transparent,
                        borderRadius: BorderRadius.circular(20.r),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.7),
                          width: 1.2,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 7.w,
                            height: 7.w,
                            decoration: const BoxDecoration(
                              color: AppColors.success,
                              shape: BoxShape.circle,
                            ),
                          ),
                          SizedBox(width: 5.w),
                          Flexible(
                            child: Text(
                              context.l10n.liveAuction.toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Montserrat',
                                fontSize: 8.sp,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: 12.h),
                    // Title
                    Flexible(
                      child: Text(
                        auction.auctionTitle.isNotEmpty
                            ? auction.auctionTitle
                            : context.l10n.coreCategoryAuction(
                                auction.category,
                              ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Montserrat',
                          fontSize: 14.sp,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          height: 1.2,
                        ),
                      ),
                    ),
                    SizedBox(height: 8.h),
                    // Timer
                    _AuctionTimer(endAt: auction.endAt),
                    SizedBox(height: 14.h),
                    // Bid Now pill
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 16.w,
                        vertical: 5.h,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(28.r),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.15),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              context.l10n.bid_now,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Montserrat',
                                fontSize: 10.sp,
                                fontWeight: FontWeight.w600,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                          SizedBox(width: 5.w),
                          Icon(
                            Icons.arrow_forward_rounded,
                            size: 13.r,
                            color: AppColors.primary,
                          ),
                        ],
                      ),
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

// ─────────────────────────────────────────────────────────────────────────────
// Auction timer — hourglass emoji + "XXh XXm left" plain text
// ─────────────────────────────────────────────────────────────────────────────

class _AuctionTimer extends StatefulWidget {
  final String endAt;
  const _AuctionTimer({required this.endAt});

  @override
  State<_AuctionTimer> createState() => _AuctionTimerState();
}

class _AuctionTimerState extends State<_AuctionTimer> {
  Timer? _timer;
  String _label = '';

  @override
  void initState() {
    super.initState();
    _update();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => _update());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _update() {
    if (!mounted) return;
    setState(() => _label = _remaining(widget.endAt));
  }

  static String _remaining(String endAt) {
    final end = parseAuctionEnd(endAt);
    if (end == null) return endAt;
    final diff = end.difference(DateTime.now());
    if (diff.isNegative) return appL10n.coreEnded;
    final totalH = diff.inHours;
    final mins = diff.inMinutes % 60;
    if (totalH >= 24) {
      final days = totalH ~/ 24;
      return appL10n.coreTimeLeftDh(days, totalH % 24);
    }
    return appL10n.coreTimeLeftHm(totalH, mins);
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('⏳', style: TextStyle(fontSize: 14)),
        SizedBox(width: 5.w),
        Flexible(
          child: Text(
            _label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Montserrat',
              fontSize: 13.sp,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Most Bought Vehicles List
// ─────────────────────────────────────────────────────────────────────────────

// ─────────────────────────────────────────────────────────────────────────────
// Most Bought Categories Grid — 2-column
// ─────────────────────────────────────────────────────────────────────────────

class _MostBoughtCategoriesGrid extends StatelessWidget {
  final List<DashboardCategory> categories;
  const _MostBoughtCategoriesGrid({required this.categories});

  @override
  Widget build(BuildContext context) {
    final items = categories.take(4).toList();
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 16.w),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 12.h,
          crossAxisSpacing: 12.w,
          childAspectRatio: 0.98,
        ),
        itemCount: items.length,
        itemBuilder: (_, i) => _CategoryCard(category: items[i]),
      ),
    );
  }
}

class _CategoryCard extends StatelessWidget {
  final DashboardCategory category;
  const _CategoryCard({required this.category});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        final entity = VehicleCategoryEntity(
          categoryCode: category.categoryCode,
          categoryName: category.categoryName,
          vehicleCount: category.vehicleCount,
          categoryPlan: category.categoryPlan,
          subscriptionAmount: category.subscriptionAmount,
        );
        Get.toNamed(
          AppRoutes.buyVehicleListings,
          arguments: {'category': entity},
        );
      },
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(color: AppColors.grey200),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 10,
              spreadRadius: 1,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: FestiveCard(
          radius: 15.r,
          tint: false,
          onTop: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(16.r),
                  ),
                  child: ColoredBox(
                    color: AppColors.grey50,
                    child: category.iconUrl.isNotEmpty
                        ? Image.network(
                            category.iconUrl,
                            height: double.infinity,
                            width: double.infinity,
                            fit: BoxFit.contain,
                            // Vehicle sits on the bottom edge, right above its name.
                            alignment: Alignment.bottomCenter,
                            errorBuilder: (_, __, ___) => _placeholder(),
                          )
                        : _placeholder(),
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(12.w, 4.h, 8.w, 10.h),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      category.categoryName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Montserrat',
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                context.l10n.coreAvailable,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Plus Jakarta Sans',
                                  fontSize: 9.sp,
                                  color: AppColors.grey500,
                                ),
                              ),
                              Text(
                                '${category.vehicleCount}',
                                style: TextStyle(
                                  fontFamily: 'Montserrat',
                                  fontSize: 11.sp,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 8.w,
                            vertical: 5.h,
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
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                context.l10n.buyNow,
                                maxLines: 1,
                                style: TextStyle(
                                  fontFamily: 'Montserrat',
                                  fontSize: 9.sp,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                              SizedBox(width: 3.w),
                              Icon(
                                Icons.arrow_forward_rounded,
                                size: 9.r,
                                color: Colors.white,
                              ),
                            ],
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

  Widget _placeholder() => Container(
    color: AppColors.grey100,
    child: Center(
      child: Icon(
        Icons.directions_car_outlined,
        size: 28.r,
        color: AppColors.grey400,
      ),
    ),
  );
}

// ─────────────────────────────────────────────────────────────────────────────
// Home Categories Grid — static 6 items, 3-col, same style as CategoriesScreen
// ─────────────────────────────────────────────────────────────────────────────

class _HomeCategoriesGrid extends StatelessWidget {
  const _HomeCategoriesGrid();

  @override
  Widget build(BuildContext context) {
    final items = CategoriesController.categories;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 16.w),
      child: GridView.builder(
        key: HomeTourKeys.services,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          mainAxisSpacing: 12.h,
          crossAxisSpacing: 12.w,
          childAspectRatio: 1,
        ),
        itemCount: items.length,
        itemBuilder: (_, i) => _HomeCategoryCard(item: items[i]),
      ),
    );
  }
}

class _HomeCategoryCard extends StatelessWidget {
  final CategoryItem item;
  const _HomeCategoryCard({required this.item});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Get.find<CategoriesController>().onCategoryTapped(item),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(color: const Color(0xFF9A0800), width: 1.2),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: FestiveCard(
          radius: 15.r,
          child: LayoutBuilder(
            builder: (_, constraints) {
              final cardWidth = constraints.maxWidth;
              final pillWidth = cardWidth - 16.w; // 8w padding each side
              return Column(
                children: [
                  // Character image — upper portion
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(8.w, 10.h, 8.w, 4.h),
                      child: FestiveServiceImage(item.assetPath),
                    ),
                  ),
                  // Gradient filled pill label at the bottom
                  Padding(
                    padding: EdgeInsets.fromLTRB(8.w, 0, 8.w, 8.h),
                    child: GradientButton.filled(
                      text: item.localizedShortTitle(context),
                      onPressed: () => Get.find<CategoriesController>()
                          .onCategoryTapped(item),
                      width: pillWidth,
                      height: 24.h,
                      fontSize: 9.sp,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
class _RadialGlowPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    // Base fill
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Paint()..color = const Color(0xFF1E1E1E),
    );
    // Radial glow — centered in the card
    final center = Offset(size.width * 0.5, size.height * 0.5);
    final radius = size.width * 0.55;
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFFBB2625).withValues(alpha: 0.55),
          const Color(0xFFBB2625).withValues(alpha: 0.15),
          const Color(0xFF1E1E1E).withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.45, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, paint);
  }

  @override
  bool shouldRepaint(_RadialGlowPainter old) => false;
}

// ─────────────────────────────────────────────────────────────────────────────
// Inspection Banner
// ─────────────────────────────────────────────────────────────────────────────

/// Inspection entry rule: vendors / agents / mechanics get the agent form,
/// everyone else the customer form. Shared by the inspection banner and ad
/// banners that point at inspection.
Future<void> _openInspectionByRole() async {
  final userType =
      await SecureStorageService.to.read(StorageKeys.userType) ?? '';
  final normalized = userType.toUpperCase().trim();
  if (normalized == 'VENDOR' ||
      normalized == 'AGENT' ||
      normalized == 'MECHANIC') {
    Get.toNamed(AppRoutes.agentValuationForm);
  } else {
    Get.toNamed(AppRoutes.customerValuationForm);
  }
}

class _InspectionBanner extends StatelessWidget {
  const _InspectionBanner();

  Future<void> _openInspection() => _openInspectionByRole();

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _openInspection,
      child: Container(
        margin: EdgeInsets.symmetric(horizontal: 16.w),
        // bottom padding gives room for the overflowing 3D image
        padding: EdgeInsets.only(bottom: 28.h),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // ── Card ─────────────────────────────────────────────
            Container(
              height: 200.h,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(4.r),
                color: const Color(0xFF1E1E1E),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.35),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18.r),
                child: Stack(
                  children: [
                    // Radial glow — centered
                    Positioned.fill(
                      child: CustomPaint(painter: _RadialGlowPainter()),
                    ),
                    // Content
                    Padding(
                      padding: EdgeInsets.fromLTRB(20.w, 20.h, 20.w, 20.h),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Title spans full width
                          Text(
                            context.l10n.isYourVehicleReadyForInspection,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: 14.sp,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                              height: 1.3,
                            ),
                          ),
                          SizedBox(height: 12.h),
                          // Subtitle + button pushed to the right of the figure
                          Expanded(
                            child: Padding(
                              padding: EdgeInsets.only(left: 155.w),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Flexible(
                                    child: Text(
                                      context.l10n.inspectionBannerSubtitle,
                                      maxLines: 3,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'Plus Jakarta Sans',
                                        fontSize: 11.sp,
                                        color: Colors.white.withValues(
                                          alpha: 0.85,
                                        ),
                                        height: 1.45,
                                      ),
                                    ),
                                  ),
                                  SizedBox(height: 14.h),
                                  Container(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 16.w,
                                      vertical: 6.h,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(28.r),
                                      boxShadow: [
                                        BoxShadow(
                                          color: const Color(
                                            0xFFBB2625,
                                          ).withValues(alpha: 0.45),
                                          blurRadius: 10,
                                          offset: const Offset(0, 4),
                                        ),
                                      ],
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Flexible(
                                          child: Text(
                                            context.l10n.inspectNow,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontFamily: 'Montserrat',
                                              fontSize: 12.sp,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.primary,
                                            ),
                                          ),
                                        ),
                                        SizedBox(width: 6.w),
                                        Icon(
                                          Icons.arrow_forward_rounded,
                                          size: 14.r,
                                          color: AppColors.primary,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // ── 3D figure — overflows bottom of card ─────────────
            Positioned(
              left: -4.w,
              bottom: -28.h,
              child: Image.asset(
                AppAssets.inspectionDashboardIcon,
                height: 185.h,
                fit: BoxFit.contain,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// FMS Items 2×2 Grid
// ─────────────────────────────────────────────────────────────────────────────

class _FmsItemsGrid extends StatelessWidget {
  final List<SparePartDashboard> spares;
  const _FmsItemsGrid({required this.spares});

  @override
  Widget build(BuildContext context) {
    final items = spares.take(4).toList();
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 16.w),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 12.h,
          crossAxisSpacing: 12.w,
          childAspectRatio: 1.1,
        ),
        itemCount: items.length,
        itemBuilder: (_, i) => _FmsItemCard(spare: items[i]),
      ),
    );
  }
}

class _FmsItemCard extends StatelessWidget {
  final SparePartDashboard spare;
  const _FmsItemCard({required this.spare});

  @override
  Widget build(BuildContext context) {
    final imageUrl = spare.photos.isNotEmpty ? spare.photos.first : '';
    return GestureDetector(
      onTap: () =>
          Get.toNamed(AppRoutes.spareDetail, arguments: {'spare': spare}),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(12.r),
          border: Border.all(color: AppColors.grey200),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.10),
              blurRadius: 12,
              spreadRadius: 1,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Image
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.vertical(top: Radius.circular(12.r)),
                child: imageUrl.isNotEmpty
                    ? Image.network(
                        imageUrl,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => _placeholder(),
                      )
                    : _placeholder(),
              ),
            ),
            // Details
            Padding(
              padding: EdgeInsets.all(8.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    spare.spareName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Montserrat',
                      fontSize: 11.sp,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  SizedBox(height: 2.h),
                  Text(
                    '₹${spare.price}',
                    style: TextStyle(
                      fontFamily: 'Montserrat',
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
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

  Widget _placeholder() => Container(
    color: AppColors.grey100,
    child: Center(
      child: Icon(Icons.build_outlined, color: AppColors.grey400, size: 28.r),
    ),
  );
}

// ─────────────────────────────────────────────────────────────────────────────
// Ad Banner — renders a full-width image banner from DashboardAdvertisement
// ─────────────────────────────────────────────────────────────────────────────

/// Opens what an ad points at: a screen of the app or a web address. Shared by the banners and the flash ad.
Future<void> _openAdTarget(String type, String value) async {
  if (type == 'internal_screen') {
    // Internal route — map redirect_value string to route
    final route = _resolveRoute(value);
    if (route == AppRoutes.auctionCategory ||
        route == AppRoutes.auctionCategory) {
      // Auction banners need the SUBT001 subscription: active ->
      // auction module, otherwise -> choose-a-plan screen.
      await _openAuction(route: route!);
    } else if (route == AppRoutes.inspectionHome) {
      // Same role rule as the inspection banner.
      await _openInspectionByRole();
    } else if (route != null) {
      Get.toNamed(route);
    }
  } else {
    // External URL
    final uri = Uri.tryParse(value);
    if (uri != null && await canLaunchUrl(uri)) {
      launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }
}

/// Map the redirect_value string from the API to an actual route constant.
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
    case 'AppRoutes.inspectionHome':
      return AppRoutes.inspectionHome;
    case 'AppRoutes.serviceSupport':
      return AppRoutes.serviceSupport;
    default:
      // If the value itself looks like a route path, use it directly
      if (value.startsWith('/')) return value;
      return null;
  }
}

Future<void> _openFlashAd(FlashAd ad) async {
  AdTapActions.recordTap(
    kind: AdTapActions.kindFlashAd,
    adId: ad.id,
    surface: FlashAd.surface,
  );
  if (ad.redirectValue == AppRoutes.home) return; // already there
  if (ad.redirectValue == AppRoutes.rewards) {
    AdTapActions.openRewardsTab();
    return;
  }
  await _openAdTarget(ad.redirectType, ad.redirectValue);
}

class _AdBanner extends StatelessWidget {
  final DashboardAdvertisement ad;
  const _AdBanner({required this.ad});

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
        await _openAdTarget(ad.redirectType, ad.redirectValue);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(6.r),
          child: SizedBox(
            height: 160.h,
            width: double.maxFinite,
            // Shimmer while loading, and retries by itself if the download fails (it used to stay empty
            // until a pull-to-refresh).
            child: ad.bannerImageUrl.isNotEmpty
                ? RetryingNetworkImage(url: ad.bannerImageUrl)
                : const SizedBox.shrink(),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Insurance Banner
// ─────────────────────────────────────────────────────────────────────────────

class _InsuranceBanner extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Get.toNamed(AppRoutes.insuranceFinance),
      child: Container(
        margin: EdgeInsets.symmetric(horizontal: 16.w),
        // bottom padding gives room for the overflowing 3D image
        padding: EdgeInsets.only(bottom: 28.h),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // ── Card ─────────────────────────────────────────────
            Container(
              height: 200.h,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(4.r),
                color: const Color(0xFF1E1E1E),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.35),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18.r),
                child: Stack(
                  children: [
                    // Radial glow — same as inspection
                    Positioned.fill(
                      child: CustomPaint(painter: _RadialGlowPainter()),
                    ),
                    // Content
                    Padding(
                      padding: EdgeInsets.fromLTRB(20.w, 20.h, 20.w, 20.h),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Title spans full width
                          Text(
                            context.l10n.isYourVehicleLookingForInsurance,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: 14.sp,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                              height: 1.3,
                            ),
                          ),
                          SizedBox(height: 12.h),
                          // Subtitle + button pushed to the right of the image
                          Expanded(
                            child: Padding(
                              padding: EdgeInsets.only(left: 180.w),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Flexible(
                                    child: Text(
                                      context.l10n.insuranceBannerSubtitle,
                                      maxLines: 3,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'Plus Jakarta Sans',
                                        fontSize: 11.sp,
                                        color: Colors.white.withValues(
                                          alpha: 0.85,
                                        ),
                                        height: 1.45,
                                      ),
                                    ),
                                  ),
                                  SizedBox(height: 14.h),
                                  Container(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 16.w,
                                      vertical: 6.h,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(28.r),
                                      boxShadow: [
                                        BoxShadow(
                                          color: const Color(
                                            0xFFBB2625,
                                          ).withValues(alpha: 0.45),
                                          blurRadius: 10,
                                          offset: const Offset(0, 4),
                                        ),
                                      ],
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Flexible(
                                          child: Text(
                                            context.l10n.applyNow,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontFamily: 'Montserrat',
                                              fontSize: 12.sp,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.primary,
                                            ),
                                          ),
                                        ),
                                        SizedBox(width: 6.w),
                                        Icon(
                                          Icons.arrow_forward_rounded,
                                          size: 14.r,
                                          color: AppColors.primary,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // ── 3D vehicle + clipboard — overflows bottom ─────────
            Positioned(
              left: -4.w,
              bottom: -28.h,
              child: Image.asset(
                AppAssets.insuranceDashboardIcon,
                height: 185.h,
                fit: BoxFit.contain,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Spare Support Near You — CE & CV tiles
// ─────────────────────────────────────────────────────────────────────────────

class _SpareSupportSection extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 16.w),
      child: Row(
        children: [
          Expanded(
            child: _SpareSupportTile(
              icon: AppAssets.homeCE,
              title: context.l10n.constructionEquipmentCe,
              subtitle: context.l10n.spareSupportTileSubtitle,
              onTap: () => Get.toNamed(
                AppRoutes.shopList,
                arguments: {'category': 'CE'},
              ),
            ),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: _SpareSupportTile(
              icon: AppAssets.homeCV,
              title: context.l10n.commercialVehicleCv,
              subtitle: context.l10n.spareSupportTileSubtitle,
              onTap: () => Get.toNamed(
                AppRoutes.shopList,
                arguments: {'category': 'CV'},
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SpareSupportTile extends StatelessWidget {
  final String icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _SpareSupportTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Stack(
        children: [
          // Gradient border wrapper
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14.r),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.ctaGradientStart, AppColors.ctaGradientEnd],
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.10),
                  blurRadius: 12,
                  spreadRadius: 1,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Container(
              margin: const EdgeInsets.all(1.5), // border thickness
              padding: EdgeInsets.all(14.w),
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(13.r),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Image.asset(icon, height: 54.h, fit: BoxFit.contain),
                  SizedBox(height: 10.h),
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Montserrat',
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  SizedBox(height: 4.h),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Plus Jakarta Sans',
                      fontSize: 10.sp,
                      color: AppColors.grey500,
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Arrow badge pinned to top-right of the card
          Positioned(
            top: 10.h,
            right: 10.w,
            child: Container(
              width: 24.w,
              height: 24.w,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppColors.ctaGradientStart,
                    AppColors.ctaGradientEnd,
                  ],
                ),
                borderRadius: BorderRadius.circular(12.r),
              ),
              child: Icon(
                Icons.arrow_outward_rounded,
                color: Colors.white,
                size: 13.r,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Error State
// ─────────────────────────────────────────────────────────────────────────────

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
            Icon(
              Icons.error_outline_rounded,
              color: AppColors.primary,
              size: 56.r,
            ),
            SizedBox(height: 16.h),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 14.sp,
                color: AppColors.grey600,
              ),
            ),
            SizedBox(height: 20.h),
            GradientButton.filled(
              text: context.l10n.retry,
              onPressed: onRetry,
              width: 120.w,
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Mechanics Marquee — 2 rows, infinite auto-scroll, row 2 reversed direction
// ─────────────────────────────────────────────────────────────────────────────

// Static mechanic data — city labels paired with SVG assets
const _kMechanicCities = [
  'Vijayawada',
  'Hyderabad',
  'Vizag',
  'Guntur',
  'Vijayawada',
  'Hyderabad',
  'Vizag',
  'Guntur',
];

class _MechanicsMarquee extends StatelessWidget {
  const _MechanicsMarquee();

  @override
  Widget build(BuildContext context) {
    final icons = AppAssets.mechanicIcons;
    // A whole number of icon cycles, so one cycle of scrolling then wrapping
    // back looks identical (seamless loop).
    final count = icons.length * 6;
    final row1 = List.generate(
      count,
      (i) => _MechanicCardData(
        svgPath: icons[i % icons.length],
        city: _kMechanicCities[i % _kMechanicCities.length],
      ),
    );
    final row2 = List.generate(
      count,
      (i) => _MechanicCardData(
        svgPath: icons[(i + 3) % icons.length],
        city: _kMechanicCities[(i + 2) % _kMechanicCities.length],
      ),
    );

    return Column(
      children: [
        // Row 1 — scrolls left
        _MarqueeRow(items: row1, cycle: icons.length, reverse: false),
        SizedBox(height: 12.h),
        // Row 2 — scrolls right (opposite)
        _MarqueeRow(items: row2, cycle: icons.length, reverse: true),
      ],
    );
  }
}

class _MechanicCardData {
  final String svgPath;
  final String city;
  const _MechanicCardData({required this.svgPath, required this.city});
}

class _MarqueeRow extends StatefulWidget {
  final List<_MechanicCardData> items;

  /// How many items make one repeating pattern (the number of distinct icons).
  final int cycle;
  final bool reverse;
  const _MarqueeRow({
    required this.items,
    required this.cycle,
    required this.reverse,
  });

  @override
  State<_MarqueeRow> createState() => _MarqueeRowState();
}

class _MarqueeRowState extends State<_MarqueeRow>
    with SingleTickerProviderStateMixin {
  late final ScrollController _ctrl;
  late final AnimationController _anim;
  // Each card width + gap
  static const double _cardW = 110;
  static const double _gap = 10;
  static const double _itemStride = _cardW + _gap;
  static const double _pixelsPerSecond = 50;

  /// One repeating pattern of cards, in pixels.
  double get _period => widget.cycle * _itemStride;

  /// Start two cycles in, so there is room to move one cycle either way.
  double get _base => _period * 2;

  @override
  void initState() {
    super.initState();
    _ctrl = ScrollController(initialScrollOffset: _base);
    // Drive the scroll with per-frame jumpTo, NOT animateTo: while a scroll
    // view runs an animateTo it ignores pointer events, which made the cards
    // untappable. jumpTo keeps the list idle, so taps reach the cards.
    // The position comes from marqueeOffset(): constant speed, exactly one
    // pattern per loop, independent of the list's (estimated) length.
    _anim = AnimationController(
      vsync: this,
      duration: Duration(
        milliseconds: (_period / _pixelsPerSecond * 1000).round(),
      ),
    )..addListener(_tick);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _anim.repeat();
    });
  }

  void _tick() {
    if (!_ctrl.hasClients) return;
    _ctrl.jumpTo(
      marqueeOffset(
        base: _base,
        period: _period,
        progress: _anim.value,
        reverse: widget.reverse,
      ),
    );
  }

  @override
  void dispose() {
    _anim.dispose();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Row-level tap as well: every mechanic card goes to the same place, and
    // this keeps the row tappable even if the inner list swallows the touch.
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => Get.toNamed(AppRoutes.serviceSupport),
      child: SizedBox(
        height: 160.h,
        child: ListView.separated(
          controller: _ctrl,
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.symmetric(horizontal: 16.w),
          physics: const NeverScrollableScrollPhysics(),
          itemCount: widget.items.length,
          separatorBuilder: (_, __) => SizedBox(width: _gap.w),
          itemBuilder: (_, i) => _MechanicCard(data: widget.items[i]),
        ),
      ),
    );
  }
}

class _MechanicCard extends StatelessWidget {
  final _MechanicCardData data;
  const _MechanicCard({required this.data});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Get.toNamed(AppRoutes.serviceSupport),
      child: SizedBox(
        width: 110.w,
        child: Image.asset(
          data.svgPath,
          fit: BoxFit.contain,
          width: 110.w,
          errorBuilder: (_, __, ___) => Container(
            width: 110.w,
            decoration: BoxDecoration(
              color: AppColors.grey100,
              borderRadius: BorderRadius.circular(10.r),
            ),
            child: Center(
              child: Icon(
                Icons.engineering_outlined,
                color: AppColors.grey400,
                size: 40.r,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Dashboard Shimmer — mirrors the real dashboard layout
// ─────────────────────────────────────────────────────────────────────────────

class _DashboardShimmer extends StatelessWidget {
  const _DashboardShimmer();

  Widget _sectionHeader(double titleWidth) => Padding(
    padding: EdgeInsets.symmetric(horizontal: 16.w),
    child: AppShimmer(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          SkeletonBox(width: titleWidth, height: 16.h),
          SkeletonBox(width: 56.w, height: 13.h),
        ],
      ),
    ),
  );

  /// Mirrors [_HomeCategoryCard]: maroon-outlined tile, artwork, pill label.
  Widget _homeCategoryCard() => Container(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16.r),
      border: Border.all(color: const Color(0xFF9A0800), width: 1.2),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.06),
          blurRadius: 8,
          offset: const Offset(0, 3),
        ),
      ],
    ),
    child: AppShimmer(
      child: Column(
        children: [
          Expanded(
            child: Padding(
              padding: EdgeInsets.fromLTRB(14.w, 12.h, 14.w, 6.h),
              child: const SkeletonBox(
                width: double.infinity,
                height: double.infinity,
                radius: 10,
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(8.w, 0, 8.w, 8.h),
            child: SkeletonBox(
              width: double.infinity,
              height: 24.h,
              radius: 12,
            ),
          ),
        ],
      ),
    ),
  );

  /// Mirrors [_CategoryCard]: image area, name, "available" count, Buy pill.
  Widget _mostBoughtCard() => Container(
    decoration: BoxDecoration(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(16.r),
      border: Border.all(color: AppColors.grey200),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.08),
          blurRadius: 10,
          spreadRadius: 1,
          offset: const Offset(0, 3),
        ),
      ],
    ),
    child: AppShimmer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.vertical(top: Radius.circular(16.r)),
              child: const SkeletonBox(
                width: double.infinity,
                height: double.infinity,
                radius: 0,
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(12.w, 7.h, 8.w, 12.h),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonBox(width: 100.w, height: 11.h),
                SizedBox(height: 8.h),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SkeletonBox(width: 44.w, height: 9.h),
                          SizedBox(height: 3.h),
                          SkeletonBox(width: 24.w, height: 11.h),
                        ],
                      ),
                    ),
                    SkeletonBox(width: 62.w, height: 22.h, radius: 20),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  Widget _grid({
    required int crossAxisCount,
    required int count,
    required double aspectRatio,
    required Widget Function() item,
  }) => Padding(
    padding: EdgeInsets.symmetric(horizontal: 16.w),
    child: GridView.builder(
      shrinkWrap: true,
      padding: EdgeInsets.zero,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        mainAxisSpacing: 12.h,
        crossAxisSpacing: 12.w,
        childAspectRatio: aspectRatio,
      ),
      itemCount: count,
      itemBuilder: (_, __) => item(),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      physics: const NeverScrollableScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header: location row, then avatar + search + icons ──
          Container(
            padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 12.h),
            color: AppColors.white,
            child: AppShimmer(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: Row(
                      children: [
                        SkeletonBox.circle(size: 18.r),
                        SizedBox(width: 4.w),
                        SkeletonBox(width: 140.w, height: 13.h),
                      ],
                    ),
                  ),
                  SizedBox(height: 10.h),
                  Row(
                    children: [
                      SkeletonBox.circle(size: 40.r),
                      SizedBox(width: 10.w),
                      const Expanded(
                        child: SkeletonBox(height: 40, radius: 12),
                      ),
                      SizedBox(width: 10.w),
                      SkeletonBox(width: 26.r, height: 26.r, radius: 6),
                      SizedBox(width: 10.w),
                      SkeletonBox.circle(size: 28.r),
                    ],
                  ),
                ],
              ),
            ),
          ),
          SizedBox(height: 16.h),

          // ── Live auction carousel ───────────────────────────────
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.w),
            child: AppShimmer(
              child: SkeletonBox(
                width: double.infinity,
                height: 160.h,
                radius: 16,
              ),
            ),
          ),
          SizedBox(height: 24.h),

          // ── Service categories (3-col) ──────────────────────────
          _grid(
            crossAxisCount: 3,
            count: 6,
            aspectRatio: 1,
            item: _homeCategoryCard,
          ),
          SizedBox(height: 24.h),

          // ── Most bought vehicles (2×2) ──────────────────────────
          _sectionHeader(160.w),
          SizedBox(height: 12.h),
          _grid(
            crossAxisCount: 2,
            count: 4,
            aspectRatio: 0.9,
            item: _mostBoughtCard,
          ),
          SizedBox(height: 24.h),

          // ── Inspection banner ───────────────────────────────────
          Padding(
            padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 28.h),
            child: AppShimmer(
              child: SkeletonBox(
                width: double.infinity,
                height: 200.h,
                radius: 18,
              ),
            ),
          ),
          SizedBox(height: 12.h),
        ],
      ),
    );
  }
}
