import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/design_system/molecules/custom_snackbar.dart';
import '../../../core/network/network_service.dart';
import '../../../core/network/endpoints/api_endpoints.dart';
import '../../../core/storage/secure_storage_service.dart';
import '../../../core/storage/storage_keys.dart';
import '../../../features/subscription/models/subscription_plan.dart';
import '../../../features/subscription/models/user_subscription.dart';
import '../../../features/subscription/views/single_plan_payment_screen.dart';
import '../../../routes/app_routes.dart';
import '../domain/entities/buy_vehicle_entity.dart';
import '../domain/entities/paginated_buy_vehicles_response.dart';
import '../domain/entities/subscribed_vehicle_entity.dart';
import '../domain/entities/vehicle_brand_entity.dart';
import '../domain/entities/vehicle_category_entity.dart';
import '../domain/entities/vehicle_tire_entity.dart';
import '../domain/repositories/buy_sell_repository.dart';
import '../../../core/utils/scroll_chrome.dart';
import '../../../core/services/guest_session.dart';

/// Controller managing the Buy tab: category-driven vehicle listing,
/// dynamic filters, search, pagination, and subscribed vehicles.
class BuyVehicleController extends GetxController {
  final BuySellRepository repository;

  BuyVehicleController({required this.repository});

  // ─── User ID ─────────────────────────────────────────────────

  Future<String> get _userId async =>
      await SecureStorageService.to.read(StorageKeys.userId) ?? '';

  // ─── Category State (Landing Page) ───────────────────────────

  final categories = <VehicleCategoryEntity>[].obs;
  final isLoadingCategories = false.obs;
  final hasErrorCategories = false.obs;
  final errorMessageCategories = ''.obs;
  final selectedCategory = Rxn<VehicleCategoryEntity>();

  // ─── Dynamic Filters (from vehicle-category-filters API) ─────

  final dynamicFilterOptions = <String, dynamic>{}.obs;
  final isLoadingFilters = false.obs;

  // Currently applied filter values
  final appliedFilters = <String, dynamic>{}.obs;

  // ─── Buy Vehicle List (from vehicle-category-list-by-filters) ─

  final buyVehicles = <BuyVehicleEntity>[].obs;
  final isLoadingBuyVehicles = false.obs;
  final isLoadingMoreBuyVehicles = false.obs;
  final hasErrorBuyVehicles = false.obs;
  final errorMessageBuyVehicles = ''.obs;

  /// Ads returned from the API for this listing — used to interleave in the view.
  final feedAds = <ListingAd>[].obs;
  final buyPage = 1.obs;
  final buyTotalPages = 1.obs;
  final buyTotalCount = 0.obs;
  final hasMoreBuyVehicles = true.obs;

  // ─── Wishlist list (vehicle-category-list-by-filters, is_interested: yes) ─

  final wishlistVehicles = <BuyVehicleEntity>[].obs;
  final isLoadingWishlist = false.obs;
  final isLoadingMoreWishlist = false.obs;
  final hasErrorWishlist = false.obs;
  final hasMoreWishlist = true.obs;
  final wishlistPage = 1.obs;
  final wishlistTotalCount = 0.obs;

  // ─── Subscribed Vehicles ─────────────────────────────────────

  final subscribedVehicles = <SubscribedVehicleEntity>[].obs;
  final isLoadingSubscribed = false.obs;
  final isLoadingMoreSubscribed = false.obs;

  // ─── Wishlist (local session state) ──────────────────────────

  /// Set of vehicle IDs the user has wishlisted this session.
  final wishlistedIds = <String>{}.obs;

  bool isWishlisted(String vehicleId) => wishlistedIds.contains(vehicleId);

  /// Marks vehicles the API reports as `is_interested == "yes"` as wishlisted.
  void _seedInterested(Iterable<BuyVehicleEntity> vehicles) {
    for (final v in vehicles) {
      if (v.isInterested) wishlistedIds.add(v.sbVehicleId);
    }
  }

  /// Toggles wishlist state and tells the server (`is_interested` yes / no).
  /// Keeps the heart in its new state optimistically; reverts on failure.
  Future<void> toggleWishlist(BuyVehicleEntity vehicle) async {
    if (!GuestSession.requireSignIn()) return; // browsing as guest: ask to sign in
    final id = vehicle.sbVehicleId;
    final wasWishlisted = wishlistedIds.contains(id);

    // Optimistic toggle
    if (wasWishlisted) {
      wishlistedIds.remove(id);
      final index = wishlistVehicles.indexWhere((v) => v.sbVehicleId == id);
      final removed = index >= 0 ? wishlistVehicles.removeAt(index) : null;
      try {
        final ok = await _setInterest(vehicle, 'no');
        if (!ok) throw Exception('server refused');
      } catch (_) {
        // Revert on failure: keep the vehicle wishlisted
        wishlistedIds.add(id);
        if (removed != null) {
          wishlistVehicles.insert(index.clamp(0, wishlistVehicles.length), removed);
        }
        try {
          Get.snackbar(
            appL10n.spareError,
            appL10n.somethingWentWrong,
            snackPosition: SnackPosition.TOP,
          );
        } catch (_) {
          // no screen to show it on; the wishlist state is already restored
        }
      }
      return;
    }

    wishlistedIds.add(id);
    try {
      await submitInterest(vehicle);
    } catch (_) {
      // Revert on failure
      wishlistedIds.remove(id);
    }
  }

  /// Records is_interested = [value] ('yes' | 'no') for the vehicle. True when the server accepted it.
  Future<bool> _setInterest(BuyVehicleEntity vehicle, String value) async {
    final uid = await _userId;
    final result = await repository.userInterest(
      vehicleId: vehicle.sbVehicleId,
      userId: uid,
      vehicleOffer: null,
      isInterested: value,
      ownerDetailsAccess: '',
      vehicleDetailsAccess: '',
      inspectionRequest: '',
    );
    return result['status'] == 'success';
  }

  /// The user's wishlist: every category, only vehicles they marked interested.
  Future<void> fetchWishlist({bool isRefresh = false}) async {
    if (isLoadingWishlist.value || isLoadingMoreWishlist.value) return;
    if (isRefresh) {
      wishlistPage.value = 1;
      hasMoreWishlist.value = true;
    }
    if (!hasMoreWishlist.value && !isRefresh) return;

    final isFirstPage = wishlistPage.value == 1;
    if (isFirstPage) {
      isLoadingWishlist.value = true;
      hasErrorWishlist.value = false;
    } else {
      isLoadingMoreWishlist.value = true;
    }

    try {
      final uid = await _userId;
      final result = await repository.listVehiclesByCategoryFilters(
        userId: uid,
        categoryCode: 'all',
        limit: _limit,
        page: wishlistPage.value,
        filters: const {'is_interested': 'yes'},
      );
      _seedInterested(result.vehicles);
      if (isFirstPage) {
        wishlistVehicles.assignAll(result.vehicles);
      } else {
        wishlistVehicles.addAll(result.vehicles);
      }
      wishlistTotalCount.value = result.totalCount;
      hasMoreWishlist.value = result.hasMore;
      wishlistPage.value = result.currentPage + 1;
    } catch (e) {
      hasErrorWishlist.value = true;
      debugPrint('🔴 [WISHLIST ERROR] $e');
    } finally {
      isLoadingWishlist.value = false;
      isLoadingMoreWishlist.value = false;
    }
  }

  Future<void> refreshWishlist() => fetchWishlist(isRefresh: true);

  final hasErrorSubscribed = false.obs;
  final errorMessageSubscribed = ''.obs;
  final subscribedPage = 1.obs;
  final subscribedTotalPages = 1.obs;
  final hasMoreSubscribed = true.obs;

  // ─── My Vehicles (Sell vehicles by user) ─────────────────────

  final myVehicles = <dynamic>[].obs;
  final isLoadingMyVehicles = false.obs;
  final hasErrorMyVehicles = false.obs;
  final errorMessageMyVehicles = ''.obs;

  // ─── Search ──────────────────────────────────────────────────

  final searchQuery = ''.obs;
  final searchController = TextEditingController();

  // ─── Owner Contact (SUBT003) ─────────────────────────────────
  // Maps vehicleId → revealed owner mobile number.
  // Populated after a successful SUBT003 subscription payment.
  final ownerPhones = <String, String>{}.obs;
  final isFetchingOwnerPhone = false.obs;

  // ─── Vehicle Access Quota (SUBT004 + free views) ─────────────

  /// Access status fetched from /vehicle-access-status
  final freeViewsAllowed = 0.obs;
  final freeViewsUsed = 0.obs;
  final freeViewsRemaining = 0.obs;
  final hasVehicleDetailsPlan = false.obs;
  final ownerContactCredits = 0.obs;
  final ownerContactAccessesPerPlan = 0.obs;
  final isLoadingAccessStatus = false.obs;

  /// Price of the user's next owner number (₹9, then ₹49, then ₹99; set by admin).
  final ownerContactPrice = 0.0.obs;

  /// "Actual" price shown struck through next to [ownerContactPrice] (₹99).
  final ownerContactActualPrice = 0.0.obs;

  /// Only users with an active SUBT004 plan can buy an owner number.
  final canBuyOwnerContact = false.obs;

  /// Vehicles for which this user has already unlocked details this session
  /// (avoids double-counting free views on repeat opens).
  final unlockedDetailVehicleIds = <String>{};

  /// Vehicles for which owner contact has been unlocked (avoids credit deduction
  /// on re-open of same seller).
  final unlockedOwnerVehicleIds = <String>{};

  // ─── Vehicle Detail (single vehicle fetch) ───────────────────
  final currentVehicleDetail = Rxn<BuyVehicleEntity>();
  final isLoadingDetail = false.obs;
  final detailError = ''.obs;

  // ─── Tab State ───────────────────────────────────────────────

  final selectedTabIndex = 0.obs; // 0=All, 1=My Vehicles, 2=Subscribed

  // ─── Supporting Data ─────────────────────────────────────────

  final brands = <VehicleBrandEntity>[].obs;
  final tyres = <VehicleTireEntity>[].obs;
  final filterStates = <Map<String, String>>[].obs; // [{state_id, state_name}]
  final isLoadingFilterStates = false.obs;

  // ─── Scroll Controller ──────────────────────────────────────

  final scrollController = ScrollController();

  // ─── Debounce Timer ──────────────────────────────────────────

  Timer? _searchDebounce;

  // ─── Constants ───────────────────────────────────────────────

  static const int _limit = 10;

  // ─── Lifecycle ───────────────────────────────────────────────

  @override
  void onInit() {
    super.onInit();
    searchController.addListener(_onSearchChanged);
    fetchCategories();
    fetchAccessStatus(); // load quota on Buy & Sell entry
    fetchSubscribedVehicles();
  }

  // ── Hide search / filter / bottom nav while the list is scrolling ─────────
  final ScrollChrome _chrome = ScrollChrome();

  /// True while the user is scrolling; the bars come back once it stops.
  RxBool get chromeHidden => _chrome.hidden;

  /// Call from the list's NotificationListener (never consumes the event).
  bool onListScroll(ScrollNotification n) => _chrome.onNotification(n);

  @override
  void onClose() {
    _chrome.dispose();
    searchController.removeListener(_onSearchChanged);
    searchController.dispose();
    scrollController.dispose();
    _searchDebounce?.cancel();
    super.onClose();
  }

  // ─── Search Listener ─────────────────────────────────────────

  void _onSearchChanged() {
    searchQuery.value = searchController.text.trim();
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 400), () {
      if (selectedCategory.value != null) {
        fetchVehiclesByCategoryFilters(isRefresh: true);
      }
    });
  }

  // ─── Categories (Landing Page) ────────────────────────────────

  Future<void> fetchCategories() async {
    isLoadingCategories.value = true;
    hasErrorCategories.value = false;
    errorMessageCategories.value = '';
    try {
      final result = await repository.getVehicleCategories();
      print('🔵 [FETCH CATEGORIES] Fetched ${result.length} categories');
      print(
        '🔵 [FETCH CATEGORIES] Categories: ${result.map((c) => c.categoryName).join(', ')}',
      );
      categories.assignAll(result);
      if (result.isEmpty) {
        hasErrorCategories.value = true;
        errorMessageCategories.value = appL10n.spareNoCategoriesFound;
      }
    } catch (e) {
      debugPrint('🔴 [CATEGORIES ERROR] $e');
      hasErrorCategories.value = true;
      errorMessageCategories.value = appL10n.spareFailedToLoadCategories;
    } finally {
      isLoadingCategories.value = false;
    }
  }

  // ─── Select Category → Load Dynamic Filters ──────────────────

  Future<void> selectCategory(VehicleCategoryEntity category) async {
    selectedCategory.value = category;
    appliedFilters.clear();
    searchController.clear();
    searchQuery.value = '';
    buyPage.value = 1;
    hasMoreBuyVehicles.value = true;
    buyVehicles.clear();

    await Future.wait([
      fetchDynamicFilters(category.categoryCode),
      fetchVehiclesByCategoryFilters(isRefresh: true),
    ]);
  }

  void clearCategorySelection() {
    selectedCategory.value = null;
    dynamicFilterOptions.clear();
    appliedFilters.clear();
    searchController.clear();
    searchQuery.value = '';
    buyVehicles.clear();
  }

  // ─── Dynamic Filters (vehicle-category-filters API) ──────────

  Future<void> fetchDynamicFilters(String categoryCode) async {
    isLoadingFilters.value = true;
    try {
      final uid = await _userId;
      final data = await repository.getCategoryFilters(
        categoryCode: categoryCode,
        userId: uid,
      );

      final filterOptions = data['filter_options'];
      if (filterOptions is Map<String, dynamic>) {
        dynamicFilterOptions.assignAll(await _withTyreOptions(filterOptions));

        // Load master data for master-source filters in parallel
        final futures = <Future>[];
        if (filterOptions.containsKey('Brand')) {
          futures.add(_loadFilterBrands(categoryCode));
        }
        if (filterOptions.containsKey('State')) {
          futures.add(_loadFilterStates());
        }
        if (futures.isNotEmpty) await Future.wait(futures);
      } else {
        dynamicFilterOptions.clear();
      }
    } catch (e) {
      debugPrint('🔴 [DYNAMIC FILTERS ERROR] $e');
      dynamicFilterOptions.clear();
    } finally {
      isLoadingFilters.value = false;
    }
  }

  /// Tippers and trucks send `"Tyres": {"source": "master"}` with no option list, which left the
  /// filter as an empty text box. Fill its options from the tyre master; the values are the
  /// tyre codes (`tyre_10`, ...) that `vehicle-category-list-by-filters` matches on.
  Future<Map<String, dynamic>> _withTyreOptions(
    Map<String, dynamic> filterOptions,
  ) async {
    final def = filterOptions['Tyres'];
    if (def is! Map || !needsMasterOptions(def)) return filterOptions;
    try {
      final tyres = await repository.getTyres(userId: await _userId);
      if (tyres.isEmpty) return filterOptions;
      return {
        ...filterOptions,
        'Tyres': {
          ...Map<String, dynamic>.from(def),
          'options': [
            for (final t in tyres) {'label': t.tireLabel, 'value': t.tireCode},
          ],
        },
      };
    } catch (e) {
      debugPrint('🔴 [FILTER TYRES ERROR] $e');
      return filterOptions;
    }
  }

  /// A master-sourced filter definition that came without its own option list.
  @visibleForTesting
  static bool needsMasterOptions(Map def) {
    final options = def['options'];
    return def['source']?.toString() == 'master' &&
        (options is! List || options.isEmpty);
  }

  Future<void> _loadFilterBrands(String categoryCode) async {
    try {
      final result = await repository.getVehicleBrands(
        categoryCode: categoryCode,
      );
      brands.assignAll(result);
    } catch (e) {
      debugPrint('🔴 [FILTER BRANDS ERROR] $e');
    }
  }

  Future<void> _loadFilterStates() async {
    isLoadingFilterStates.value = true;
    try {
      final response = await NetworkService.to.get(ApiEndpoints.states);
      if (response.statusCode == 200) {
        final raw = response.data;
        final List<dynamic> list = (raw is Map)
            ? ((raw['data']?['states'] ?? raw['data'] ?? []) as List)
            : (raw is List ? raw : []);
        filterStates.assignAll(
          list
              .map(
                (e) => {
                  'state_id': e['state_id']?.toString() ?? '',
                  'state_name': e['state_name']?.toString() ?? '',
                },
              )
              .toList(),
        );
      }
    } catch (e) {
      debugPrint('🔴 [FILTER STATES ERROR] $e');
    } finally {
      isLoadingFilterStates.value = false;
    }
  }

  // ─── Apply / Clear Filters ───────────────────────────────────

  void applyFilter(String key, dynamic value) {
    if (value == null || value.toString().isEmpty) {
      appliedFilters.remove(key);
    } else {
      appliedFilters[key] = value;
    }
  }

  void applyFiltersAndFetch() {
    buyPage.value = 1;
    hasMoreBuyVehicles.value = true;
    buyVehicles.clear();
    fetchVehiclesByCategoryFilters(isRefresh: true);
  }

  void clearAllFilters() {
    appliedFilters.clear();
    searchController.clear();
    searchQuery.value = '';
    buyPage.value = 1;
    hasMoreBuyVehicles.value = true;
    buyVehicles.clear();
    fetchVehiclesByCategoryFilters(isRefresh: true);
  }

  bool get hasActiveFilters =>
      appliedFilters.isNotEmpty || searchQuery.value.isNotEmpty;

  int get activeFilterCount {
    int count = appliedFilters.length;
    if (searchQuery.value.isNotEmpty) count++;
    return count;
  }

  // ─── Vehicle Listing (vehicle-category-list-by-filters API) ──

  Future<void> fetchVehiclesByCategoryFilters({bool isRefresh = false}) async {
    if (selectedCategory.value == null) return;

    if (isLoadingBuyVehicles.value || isLoadingMoreBuyVehicles.value) return;

    if (isRefresh) {
      buyPage.value = 1;
      hasMoreBuyVehicles.value = true;
      buyVehicles.clear();
    }

    if (!hasMoreBuyVehicles.value && !isRefresh) return;

    final isFirstPage = buyPage.value == 1;

    if (isFirstPage) {
      isLoadingBuyVehicles.value = true;
      hasErrorBuyVehicles.value = false;
      errorMessageBuyVehicles.value = '';
    } else {
      isLoadingMoreBuyVehicles.value = true;
    }

    try {
      final uid = await _userId;

      // Build filter map including search
      final filters = <String, dynamic>{...appliedFilters};

      final result = await repository.listVehiclesByCategoryFilters(
        userId: uid,
        categoryCode: selectedCategory.value!.categoryCode,
        limit: _limit,
        page: buyPage.value,
        filters: filters.isNotEmpty ? filters : null,
      );

      if (isFirstPage) {
        _seedInterested(result.vehicles);
        buyVehicles.assignAll(result.vehicles);
        feedAds.assignAll(result.ads); // store ads on first page load
      } else {
        _seedInterested(result.vehicles);
        buyVehicles.addAll(result.vehicles);
      }

      buyTotalPages.value = result.totalPages;
      buyTotalCount.value = result.totalCount;
      hasMoreBuyVehicles.value = result.hasMore;
      buyPage.value = result.currentPage + 1;
    } catch (e) {
      hasErrorBuyVehicles.value = true;
      errorMessageBuyVehicles.value = appL10n.spareFailedToLoadVehicles;
      debugPrint('🔴 [BUY VEHICLES ERROR] $e');
    } finally {
      isLoadingBuyVehicles.value = false;
      isLoadingMoreBuyVehicles.value = false;
    }
  }

  Future<void> loadMoreBuyVehicles() async {
    await fetchVehiclesByCategoryFilters();
  }

  Future<void> refreshBuyVehiclesList() async {
    await fetchVehiclesByCategoryFilters(isRefresh: true);
  }

  // ─── Subscribed Vehicles ─────────────────────────────────────

  Future<void> fetchSubscribedVehicles({bool isRefresh = false}) async {
    if (isLoadingSubscribed.value || isLoadingMoreSubscribed.value) return;

    if (isRefresh) {
      subscribedPage.value = 1;
      hasMoreSubscribed.value = true;
      subscribedVehicles.clear();
    }

    if (!hasMoreSubscribed.value && !isRefresh) return;

    final isFirstPage = subscribedPage.value == 1;

    if (isFirstPage) {
      isLoadingSubscribed.value = true;
      hasErrorSubscribed.value = false;
      errorMessageSubscribed.value = '';
    } else {
      isLoadingMoreSubscribed.value = true;
    }

    try {
      final uid = await _userId;
      final result = await repository.listSubscribedVehicles(
        userId: uid,
        limit: _limit,
        page: subscribedPage.value,
      );

      if (isFirstPage) {
        subscribedVehicles.assignAll(result.vehicles);
      } else {
        subscribedVehicles.addAll(result.vehicles);
      }

      subscribedTotalPages.value = result.totalPages;
      hasMoreSubscribed.value = subscribedPage.value < result.totalPages;
      subscribedPage.value += 1;
    } catch (e) {
      hasErrorSubscribed.value = true;
      errorMessageSubscribed.value =
          appL10n.spareFailedToLoadSubscribedVehicles;
      debugPrint('🔴 [SUBSCRIBED VEHICLES ERROR] $e');
    } finally {
      isLoadingSubscribed.value = false;
      isLoadingMoreSubscribed.value = false;
    }
  }

  Future<void> loadMoreSubscribedVehicles() async {
    await fetchSubscribedVehicles();
  }

  Future<void> refreshSubscribedVehicles() async {
    await fetchSubscribedVehicles(isRefresh: true);
  }

  // ─── Tab Change ──────────────────────────────────────────────

  void changeTab(int index) {
    selectedTabIndex.value = index;
    if (index == 2 && subscribedVehicles.isEmpty) {
      fetchSubscribedVehicles(isRefresh: true);
    }
  }

  // ─── User Interest Actions ───────────────────────────────────

  /// Sends "is_interested: yes" for the given vehicle.
  Future<void> submitInterest(BuyVehicleEntity vehicle) async {
    if (!GuestSession.requireSignIn()) return; // browsing as guest: ask to sign in
    final uid = await _userId;
    try {
      final result = await repository.userInterest(
        vehicleId: vehicle.sbVehicleId,
        userId: uid,
        vehicleOffer: null,
        isInterested: 'yes',
        ownerDetailsAccess: '',
        vehicleDetailsAccess: '',
        inspectionRequest: '',
      );
      if (result['status'] == 'success') {
        CustomSnackbar.show(
          message: appL10n.spareSellerNotifiedOfInterest,
          type: SnackbarType.success,
        );
      } else {
        Get.snackbar(
          appL10n.spareError,
          result['message']?.toString() ??
              appL10n.spareFailedToRecordInterestShort,
          snackPosition: SnackPosition.TOP,
        );
      }
    } catch (e) {
      Get.snackbar(
        appL10n.spareError,
        appL10n.somethingWentWrong,
        snackPosition: SnackPosition.TOP,
      );
    }
  }

  /// Submits a vehicle offer. Returns error message string on validation failure,
  /// null on success.
  Future<String?> submitOffer(BuyVehicleEntity vehicle, int offerAmount) async {
    if (!GuestSession.requireSignIn()) return appL10n.guestSignInTitle; // browsing as guest: ask to sign in
    final uid = await _userId;
    try {
      final result = await repository.userInterest(
        vehicleId: vehicle.sbVehicleId,
        userId: uid,
        vehicleOffer: offerAmount,
        isInterested: '',
        ownerDetailsAccess: '',
        vehicleDetailsAccess: '',
        inspectionRequest: '',
      );
      if (result['status'] == 'success') {
        return null; // success
      } else {
        // Extract validation error details
        final errorCode = result['error']?['details']?['code']?.toString();
        if (errorCode == 'INSUFFICIENT_OFFER_AMOUNT') {
          final additional = result['additional_data'] as Map<String, dynamic>?;
          final minRequired = additional?['minimum_required'];
          return appL10n.spareOfferTooLowMinimumRequired(
            _formatNum(minRequired),
          );
        }
        return result['message']?.toString() ??
            appL10n.spareFailedToSubmitOffer;
      }
    } catch (e) {
      return appL10n.somethingWentWrong;
    }
  }

  /// Request vehicle inspection.
  /// Looks up the subscription amount and plan code from the cached categories
  /// list (fetched on Buy & Sell entry). If payment is required, navigates to
  /// the subscription screen. Otherwise calls the API directly.
  Future<void> requestInspection(BuyVehicleEntity vehicle) async {
    if (!GuestSession.requireSignIn()) return; // browsing as guest: ask to sign in
    // Find the category from the already-loaded list
    final category = categories.firstWhereOrNull(
      (c) => c.categoryCode == vehicle.categoryCode,
    );

    final amount = category?.subscriptionAmount ?? vehicle.subscriptionAmount;
    final planCode = category?.categoryPlan ?? vehicle.categoryPlan;
    final requiresPayment = amount != null && amount > 0 && planCode != null;

    if (requiresPayment) {
      final plan = SubscriptionPlan(
        typeCode: 'INSPECTION',
        planCode: planCode,
        name: appL10n.spareInspectionPlanName,
        price: amount,
        displayOrder: 0,
        status: 'active',
        featDescription: appL10n.spareProfessionalOnSiteInspectionFor(
          vehicle.categoryName,
        ),
        planMetric: 'fixed',
        planMetricValue: '',
      );

      final vehicleId = vehicle.sbVehicleId;

      Get.to(
        () => SinglePlanPaymentScreen(
          plan: plan,
          title: appL10n.requestInspection,
          subtitle: appL10n.sparePayToRequestInspection,
          onPaymentSuccess: () {
            // Navigate back to the detail screen immediately
            Get.back();
            // Then submit the inspection request + silent refresh
            unlockInspectionAndRequest(vehicleId);
          },
        ),
        transition: Transition.rightToLeft,
      );
    } else {
      // Free or no plan — call API directly
      await _submitInspectionRequest(vehicle.sbVehicleId);
    }
  }

  /// Calls userInterest with inspection_request:"yes" and shows snackbar.
  Future<void> _submitInspectionRequest(String vehicleId) async {
    final uid = await _userId;
    try {
      final result = await repository.userInterest(
        vehicleId: vehicleId,
        userId: uid,
        vehicleOffer: null,
        isInterested: '',
        ownerDetailsAccess: '',
        vehicleDetailsAccess: '',
        inspectionRequest: 'yes',
      );
      if (result['status'] == 'success') {
        CustomSnackbar.show(
          message: appL10n.spareTeamWillContactForInspection,
          type: SnackbarType.success,
        );
      } else {
        Get.snackbar(
          appL10n.spareError,
          result['message']?.toString() ??
              appL10n.spareFailedToRequestInspection,
          snackPosition: SnackPosition.TOP,
        );
      }
    } catch (e) {
      Get.snackbar(
        appL10n.spareError,
        appL10n.somethingWentWrong,
        snackPosition: SnackPosition.TOP,
      );
    }
  }

  /// After successful SUBT005 payment:
  ///   1. Call userInterest(inspectionRequest: "yes")
  ///   2. Silent-refresh vehicle detail so button flips to "Inspection Requested"
  Future<void> unlockInspectionAndRequest(String vehicleId) async {
    if (!GuestSession.requireSignIn()) return; // browsing as guest: ask to sign in
    debugPrint('🔵 unlockInspectionAndRequest: $vehicleId');
    await _submitInspectionRequest(vehicleId);
    // Silently refresh so inspection_requested flips to "yes" in the UI
    final catCode = currentVehicleDetail.value?.categoryCode ?? '';
    await fetchVehicleDetail(vehicleId, categoryCode: catCode, silent: true);
  }

  /// Calls the userInterest API with ownerDetailsAccess="yes" to reveal the
  /// owner's mobile number for [vehicleId].
  /// Called after a successful SUBT003 payment.
  Future<void> fetchOwnerPhone(String vehicleId) async {
    if (isFetchingOwnerPhone.value) return;
    isFetchingOwnerPhone.value = true;
    try {
      final uid = await _userId;
      final result = await repository.userInterest(
        vehicleId: vehicleId,
        userId: uid,
        vehicleOffer: null,
        isInterested: '',
        ownerDetailsAccess: 'yes',
        vehicleDetailsAccess: '',
        inspectionRequest: '',
      );
      debugPrint('📞 fetchOwnerPhone result: $result');
      if (result['status'] == 'success') {
        final data = result['data'] as Map<String, dynamic>?;
        final phone =
            data?['owner_mobile']?.toString() ??
            data?['seller_phone']?.toString() ??
            result['owner_mobile']?.toString();
        if (phone != null && phone.isNotEmpty) {
          ownerPhones[vehicleId] = phone;
          debugPrint('📞 Owner phone for $vehicleId: $phone');
        } else {
          debugPrint('⚠️ fetchOwnerPhone: no phone in response $result');
        }
      }
    } catch (e) {
      debugPrint('❌ fetchOwnerPhone error: $e');
    } finally {
      isFetchingOwnerPhone.value = false;
    }
  }

  /// Fetches full vehicle details by sb_vehicle_id from the listing API.
  /// [categoryCode] must match the vehicle's category so the API returns results.
  /// Stores result in [currentVehicleDetail].
  Future<void> fetchVehicleDetail(
    String sbVehicleId, {
    String categoryCode = '',
    bool silent = false,
  }) async {
    if (!silent) {
      isLoadingDetail.value = true;
      detailError.value = '';
      currentVehicleDetail.value = null;
    }
    try {
      // If no category code — call the listing API with just sb_vehicle_id
      // (deep link case where category is unknown — backend now supports this)
      if (categoryCode.isEmpty) {
        final uid = await _userId;
        final result = await repository.listVehiclesByCategoryFilters(
          userId: uid,
          categoryCode: '',
          limit: 1,
          page: 1,
          filters: {'sb_vehicle_id': sbVehicleId},
        );
        if (result.vehicles.isNotEmpty) {
          _seedInterested(result.vehicles);
          currentVehicleDetail.value = result.vehicles.first;
          final v = result.vehicles.first;
          if (v.hasOwnerAccess && (v.sellerPhone?.isNotEmpty ?? false)) {
            ownerPhones[sbVehicleId] = v.sellerPhone!;
          }
        } else if (!silent) {
          detailError.value = appL10n.spareVehicleNotFound;
        }
        return;
      }

      final uid = await _userId;
      final result = await repository.listVehiclesByCategoryFilters(
        userId: uid,
        categoryCode: categoryCode,
        limit: 1,
        page: 1,
        filters: {'sb_vehicle_id': sbVehicleId},
      );
      if (result.vehicles.isNotEmpty) {
        _seedInterested(result.vehicles);
        currentVehicleDetail.value = result.vehicles.first;
        final v = result.vehicles.first;
        if (v.hasOwnerAccess && (v.sellerPhone?.isNotEmpty ?? false)) {
          ownerPhones[sbVehicleId] = v.sellerPhone!;
        }
      } else if (!silent) {
        detailError.value = appL10n.spareVehicleNotFound;
      }
    } catch (e) {
      debugPrint('❌ fetchVehicleDetail: $e');
      if (!silent) {
        detailError.value = appL10n.spareFailedToLoadVehicleDetails;
      }
    } finally {
      if (!silent) isLoadingDetail.value = false;
    }
  }

  /// After a successful SUBT003 payment:
  ///   1. Call userInterest(ownerDetailsAccess: "yes") to unlock the contact
  ///   2. Call fetchVehicleDetail to get the fresh vehicle with owner_mobile
  Future<void> unlockOwnerContactAndRefresh(
    String sbVehicleId, {
    String categoryCode = '',
  }) async {
    if (!GuestSession.requireSignIn()) return; // browsing as guest: ask to sign in
    // Step 1: unlock owner contact. The paid credit is created when the backend records the payment; if this call
    // still gets there first it is refused (OWNER_CONTACT_PACK_REQUIRED), so retry a few times instead of leaving
    // the vehicle locked and the paid credit to be used on the next vehicle.
    const retryDelays = [Duration(seconds: 1), Duration(seconds: 2), Duration(seconds: 3)];
    for (var attempt = 0; attempt <= retryDelays.length; attempt++) {
      try {
        final uid = await _userId;
        final result = await repository.userInterest(
          vehicleId: sbVehicleId,
          userId: uid,
          vehicleOffer: null,
          isInterested: '',
          ownerDetailsAccess: 'yes',
          vehicleDetailsAccess: '',
          inspectionRequest: '',
        );
        if (result['status'] == 'success') {
          unlockedOwnerVehicleIds.add(sbVehicleId);
          debugPrint('✅ unlockOwnerContact: unlocked $sbVehicleId');
          break;
        }
        final code = _extractErrorCode(result);
        final creditNotReady = _is402(result) || code == 'OWNER_CONTACT_PACK_REQUIRED';
        debugPrint('⚠️ unlockOwnerContact: attempt ${attempt + 1} refused ($code)');
        if (!creditNotReady || attempt == retryDelays.length) break;
      } catch (e) {
        debugPrint('⚠️ unlockOwnerContact: attempt ${attempt + 1} failed: $e');
        if (attempt == retryDelays.length) break;
      }
      await Future.delayed(retryDelays[attempt]);
    }

    // Step 2: silent refresh — keeps existing UI visible while fetching.
    // Access status too: the next owner number now costs more (₹9 → ₹49 → ₹99).
    await Future.wait([
      fetchVehicleDetail(sbVehicleId, categoryCode: categoryCode, silent: true),
      fetchAccessStatus(),
    ]);
  }

  static String _formatNum(dynamic val) {
    if (val == null) return '0';
    final n =
        (val is num ? val.toDouble() : double.tryParse(val.toString()) ?? 0)
            .toInt();
    if (n <= 0) return '0';
    final s = n.toString();
    if (s.length <= 3) return s;
    final last3 = s.substring(s.length - 3);
    final rest = s.substring(0, s.length - 3);
    final buf = StringBuffer();
    int count = 0;
    for (int i = rest.length - 1; i >= 0; i--) {
      if (count > 0 && count % 2 == 0) buf.write(',');
      buf.write(rest[i]);
      count++;
    }
    return '${buf.toString().split('').reversed.join()},$last3';
  }

  // ─── Vehicle Access Quota Methods ────────────────────────────

  /// Fetches the user's current quota status from the access-status API.
  /// Should be called on Buy & Sell entry and after any plan purchase.
  Future<void> fetchAccessStatus() async {
    isLoadingAccessStatus.value = true;
    try {
      final uid = await _userId;
      final response = await repository.getVehicleAccessStatus(userId: uid);
      // Map exact API field names from /vehicle-access-status response
      freeViewsAllowed.value =
          (response['free_vehicle_details_limit'] as num?)?.toInt() ?? 0;
      freeViewsUsed.value =
          (response['free_vehicle_details_used'] as num?)?.toInt() ?? 0;
      freeViewsRemaining.value =
          (response['free_vehicle_details_remaining'] as num?)?.toInt() ?? 0;
      hasVehicleDetailsPlan.value =
          response['has_vehicle_details_plan'] == true ||
          response['has_vehicle_details_plan'] == 'true';
      ownerContactCredits.value =
          (response['owner_contact_credits_remaining'] as num?)?.toInt() ?? 0;
      ownerContactAccessesPerPlan.value =
          (response['owner_contact_accesses_per_plan'] as num?)?.toInt() ?? 0;
      ownerContactPrice.value =
          (response['owner_contact_price'] as num?)?.toDouble() ?? 0;
      ownerContactActualPrice.value =
          (response['owner_contact_actual_price'] as num?)?.toDouble() ?? 0;
      final canBuy = response['can_buy_owner_contact'];
      canBuyOwnerContact.value = canBuy == null
          ? hasVehicleDetailsPlan.value
          : (canBuy == true || canBuy == 'true');
    } catch (e) {
      debugPrint('⚠️ fetchAccessStatus error: $e');
    } finally {
      isLoadingAccessStatus.value = false;
    }
  }

  /// Calls user-interest with vehicle_details_access: "yes".
  /// Handles 402 responses:
  ///   - VEHICLE_DETAILS_PLAN_REQUIRED → push SUBT004 subscription screen
  /// Returns true if access was granted, false if paywall was shown.
  Future<bool> requestVehicleDetails(BuyVehicleEntity vehicle) async {
    if (!GuestSession.requireSignIn()) return false; // browsing as guest: ask to sign in
    final vehicleId = vehicle.sbVehicleId;

    // Already unlocked this session — free re-open
    if (unlockedDetailVehicleIds.contains(vehicleId) ||
        vehicle.hasVehicleDetailsAccess) {
      unlockedDetailVehicleIds.add(vehicleId);
      return true;
    }

    // Has active plan — no quota deduction needed
    if (hasVehicleDetailsPlan.value) {
      unlockedDetailVehicleIds.add(vehicleId);
      return true;
    }

    // No remaining free views — show paywall
    if (freeViewsRemaining.value <= 0) {
      _showVehicleDetailsPlanPaywall(vehicle);
      return false;
    }

    // Use a free view
    try {
      final uid = await _userId;
      final result = await repository.userInterest(
        vehicleId: vehicleId,
        userId: uid,
        vehicleDetailsAccess: 'yes',
      );

      final code = _extractErrorCode(result);

      if (result['status'] == 'success') {
        unlockedDetailVehicleIds.add(vehicleId);
        // Decrement local counter optimistically
        if (freeViewsRemaining.value > 0) {
          freeViewsRemaining.value--;
          freeViewsUsed.value++;
        }
        return true;
      } else if (_is402(result) || code == 'VEHICLE_DETAILS_PLAN_REQUIRED') {
        _showVehicleDetailsPlanPaywall(vehicle);
        return false;
      } else {
        CustomSnackbar.show(
          message:
              result['message']?.toString() ??
              appL10n.spareCouldNotAccessVehicleDetails,
          type: SnackbarType.error,
        );
        return false;
      }
    } catch (e) {
      debugPrint('❌ requestVehicleDetails error: $e');
      return false;
    }
  }

  /// Calls user-interest with owner_details_access: "yes".
  /// Handles 402 responses:
  ///   - OWNER_CONTACT_PACK_REQUIRED → push SUBT003 pack screen
  /// Returns true if phone was granted.
  Future<bool> requestOwnerContact(BuyVehicleEntity vehicle) async {
    if (!GuestSession.requireSignIn()) return false; // browsing as guest: ask to sign in
    final vehicleId = vehicle.sbVehicleId;

    // Already revealed this session — free re-open
    if (unlockedOwnerVehicleIds.contains(vehicleId) || vehicle.hasOwnerAccess) {
      if (vehicle.sellerPhone?.isNotEmpty == true) {
        ownerPhones[vehicleId] = vehicle.sellerPhone!;
      }
      unlockedOwnerVehicleIds.add(vehicleId);
      return true;
    }

    // No credits left: owner numbers are bought one at a time, and only by
    // users with the Vehicle Details plan (SUBT004).
    if (ownerContactCredits.value <= 0) {
      if (!hasVehicleDetailsPlan.value) {
        _showVehicleDetailsPlanPaywall(vehicle);
      } else {
        _showOwnerContactPaywall(vehicle);
      }
      return false;
    }

    try {
      final uid = await _userId;
      final result = await repository.userInterest(
        vehicleId: vehicleId,
        userId: uid,
        ownerDetailsAccess: 'yes',
      );

      final code = _extractErrorCode(result);

      if (result['status'] == 'success') {
        // Try to get phone directly from response
        final data = result['data'] as Map<String, dynamic>?;
        final phoneFromResponse =
            data?['owner_mobile']?.toString() ??
            data?['seller_phone']?.toString() ??
            data?['mobile']?.toString();

        if (phoneFromResponse != null && phoneFromResponse.isNotEmpty) {
          ownerPhones[vehicleId] = phoneFromResponse;
        }

        unlockedOwnerVehicleIds.add(vehicleId);
        if (ownerContactCredits.value > 0) ownerContactCredits.value--;

        // Always do a silent refresh to get the fresh vehicle with owner_mobile
        // populated — same pattern as unlockOwnerContactAndRefresh
        final catCode =
            currentVehicleDetail.value?.categoryCode ?? vehicle.categoryCode;
        fetchVehicleDetail(vehicleId, categoryCode: catCode, silent: true).then(
          (_) {
            // Seed from freshly fetched vehicle if not already set
            final fresh = currentVehicleDetail.value;
            if (fresh != null &&
                fresh.sbVehicleId == vehicleId &&
                fresh.hasOwnerAccess &&
                (fresh.sellerPhone?.isNotEmpty ?? false)) {
              ownerPhones[vehicleId] = fresh.sellerPhone!;
            }
          },
        );

        return true;
      } else if (code == 'VEHICLE_DETAILS_PLAN_REQUIRED') {
        hasVehicleDetailsPlan.value = false;
        canBuyOwnerContact.value = false;
        _showVehicleDetailsPlanPaywall(vehicle);
        return false;
      } else if (_is402(result) || code == 'OWNER_CONTACT_PACK_REQUIRED') {
        ownerContactCredits.value = 0;
        _showOwnerContactPaywall(vehicle);
        return false;
      } else {
        CustomSnackbar.show(
          message:
              result['message']?.toString() ??
              appL10n.spareCouldNotRevealContact,
          type: SnackbarType.error,
        );
        return false;
      }
    } catch (e) {
      debugPrint('❌ requestOwnerContact error: $e');
      return false;
    }
  }

  void _showVehicleDetailsPlanPaywall(BuyVehicleEntity vehicle) {
    Get.toNamed(
      AppRoutes.subscription,
      arguments: {
        'subscription_source': SubscriptionTypeCode.vehicleDetailsAccess,
        'title': appL10n.spareVehicleDetailsAccess,
        'subtitle': appL10n.spareVehicleDetailsAccessSubtitle,
        'pending_vehicle': vehicle,
      },
    );
  }

  void showOwnerContactPaywall(BuyVehicleEntity vehicle) =>
      _showOwnerContactPaywall(vehicle);

  void _showOwnerContactPaywall(BuyVehicleEntity vehicle) {
    final planCode = vehicle.categoryPlan;
    Get.toNamed(
      AppRoutes.subscription,
      arguments: {
        'subscription_source': SubscriptionTypeCode.ownerContact,
        'title': appL10n.spareOwnerContactPack,
        'subtitle': appL10n.spareOwnerContactPackSubtitle,
        'pending_vehicle_id': vehicle.sbVehicleId,
        'category_code': vehicle.categoryCode,
        if (planCode != null) 'plan_code_override': planCode,
      },
    );
  }

  bool _is402(Map<String, dynamic> result) {
    final status = result['code'];
    return status == 402 || status == '402';
  }

  String? _extractErrorCode(Map<String, dynamic> result) {
    return result['error']?['details']?['code']?.toString() ??
        result['error_code']?.toString();
  }

  // ─── Helpers ─────────────────────────────────────────────────

  BuyVehicleEntity? getBuyVehicleById(String id) {
    try {
      return buyVehicles.firstWhere((v) => v.sbVehicleId == id);
    } catch (_) {
      return null;
    }
  }

  SubscribedVehicleEntity? getSubscribedVehicleById(String id) {
    try {
      return subscribedVehicles.firstWhere((v) => v.sbVehicleId == id);
    } catch (_) {
      return null;
    }
  }

  /// Get display label for a filter key
  /// Shown on the applied-filter chips: the option's label (`10`, not `tyre_10`), and the
  /// brand / state name rather than its code.
  String getFilterDisplayLabel(String key, dynamic value) {
    final v = value?.toString() ?? '';
    if (key == 'Brand') {
      final b = brands.firstWhereOrNull((b) => b.brandCode == v);
      if (b != null) return b.brandName;
    }
    if (key == 'State') {
      final st = filterStates.firstWhereOrNull((s) => s['state_id'] == v);
      final name = st?['state_name'];
      if (name != null && name.isNotEmpty) return name;
    }
    final filterDef = dynamicFilterOptions[key];
    if (filterDef is Map<String, dynamic>) {
      final options = filterDef['options'] as List<dynamic>?;
      if (options != null) {
        for (final opt in options) {
          if (opt is Map && opt['value']?.toString() == v) {
            return opt['label']?.toString() ?? value.toString();
          }
        }
      }
    }
    return value.toString();
  }
}
