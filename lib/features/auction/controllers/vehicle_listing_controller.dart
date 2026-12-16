import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/design_system/molecules/custom_snackbar.dart';
import '../../../core/network/endpoints/api_endpoints.dart';
import '../../../core/network/network_service.dart';
import '../../../core/utils/scroll_chrome.dart';
import '../../../core/storage/secure_storage_service.dart';
import '../../../core/storage/storage_keys.dart';
import '../../../features/subscription/models/user_subscription.dart';
import '../../../features/subscription/services/subscription_guard_service.dart';
import '../../../routes/app_routes.dart';
import '../data/repositories/auction_repository_impl.dart';
import '../domain/entities/auction_entity.dart';
import '../domain/entities/bid_entity.dart';
import '../domain/repositories/auction_repository.dart';
import '../models/auction_pagination.dart';
import '../models/pending_bid.dart';
import '../models/vehicle_listing.dart';
import '../services/auto_bid_service.dart';
import '../services/bid_flow.dart';
import '../services/vehicle_listing_service.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/services/guest_session.dart';

class VehicleListingController extends GetxController
    with GetTickerProviderStateMixin, WidgetsBindingObserver {
  final VehicleListingService _service;
  final AuctionRepository _repository;

  /// Vehicle type from the selected category, e.g. '2w', '4w', 'cv'
  final String vehicleType;

  /// Display title shown in the screen header
  final String auctionTitle;

  /// Bid increment amount for this vehicle category
  final int bidIncrementAmount;

  /// When set, only this auction's vehicles are listed (opened from the
  /// home live-auction banner). Empty = every auction of [vehicleType].
  final String auctionId;

  /// Tab to open on: 0 live, 1 closing today, 2 upcoming.
  final int initialTab;

  static const _tabTypes = [
    'live_auctions',
    'closing_today',
    'upcoming_auctions',
  ];

  VehicleListingController({
    String auctionType =
        'live_auctions', // kept for compat, ignored (tab drives it)
    required this.vehicleType,
    this.auctionTitle = '',
    this.bidIncrementAmount = 5000,
    this.auctionId = '',
    this.initialTab = 0,
    VehicleListingService? service,
    AuctionRepository? repository,
  }) : _service = service ?? VehicleListingService(),
       _repository = repository ?? AuctionRepositoryImpl();

  // ─── Tab state ────────────────────────────────────────────────
  late final TabController tabController;

  final _tabVehicles = [
    <VehicleListing>[].obs,
    <VehicleListing>[].obs,
    <VehicleListing>[].obs,
  ];
  final _tabPagination = [
    Rx<AuctionPagination>(AuctionPagination.empty()),
    Rx<AuctionPagination>(AuctionPagination.empty()),
    Rx<AuctionPagination>(AuctionPagination.empty()),
  ];
  final _tabLoading = [true.obs, false.obs, false.obs];
  final _tabLoadingMore = [false.obs, false.obs, false.obs];
  final _tabError = [''.obs, ''.obs, ''.obs];
  final _tabPage = [1, 1, 1];
  final _tabInitialized = [false, false, false];

  final scrollControllers = List.generate(3, (_) => ScrollController());

  RxList<VehicleListing> tabVehicles(int i) => _tabVehicles[i];
  Rx<AuctionPagination> tabPagination(int i) => _tabPagination[i];
  RxBool tabLoading(int i) => _tabLoading[i];
  RxBool tabLoadingMore(int i) => _tabLoadingMore[i];
  RxString tabError(int i) => _tabError[i];

  // ─── Filter state ─────────────────────────────────────────────
  final selectedRegion = Rxn<RegionEntity>();
  final selectedState = Rxn<StateByRegionEntity>();

  /// City filter: `{city_id, city_name}` from GET /location/cities for the
  /// chosen state, sent as `city_id`. Cleared whenever the state changes.
  final selectedCity = Rxn<Map<String, String>>();
  final cities = <Map<String, String>>[].obs;
  final isLoadingCities = false.obs;
  final selectedCategory = RxnString();
  final selectedVehicleTypeFilter = RxnString(); // For filter dropdown

  /// "Bank Name" filter: a bank from GET /auctions/auction-banks, sent as
  /// `bank_name` (matched on each vehicle's bank). null = all banks.
  /// The list only holds banks with vehicles in this category's auctions of
  /// the open tab, and is reloaded when the tab changes.
  final selectedBank = RxnString();
  final banks = <String>[].obs;
  final isLoadingBanks = false.obs;

  final regions = <RegionEntity>[].obs;
  final statesByRegion = <StateByRegionEntity>[].obs;
  final vehicleTypes =
      <Map<String, dynamic>>[].obs; // From live-auction-category-counts
  final categories = <Map<String, String>>[].obs; // From admin categories API

  final isLoadingRegions = false.obs;
  final isLoadingStatesByRegion = false.obs;
  final isLoadingVehicleTypes = false.obs;
  final isLoadingCategories = false.obs;

  // backup for cancel
  RegionEntity? _backupRegion;
  StateByRegionEntity? _backupState;
  Map<String, String>? _backupCity;
  List<Map<String, String>> _backupCities = const [];
  String? _backupCategory;
  String? _backupVehicleTypeFilter;
  String? _backupBank;

  bool get hasActiveFilters =>
      selectedRegion.value != null ||
      selectedState.value != null ||
      selectedCity.value != null ||
      selectedCategory.value != null ||
      selectedBank.value != null ||
      selectedVehicleTypeFilter.value != null;

  // ─── Search ───────────────────────────────────────────────────
  final searchQuery = ''.obs;
  final TextEditingController searchController = TextEditingController();
  final isSearching = false.obs;
  final searchResults = <VehicleListing>[].obs;
  final searchPagination = Rx<AuctionPagination>(AuctionPagination.empty());
  final searchError = ''.obs;
  int _searchPage = 1;
  Worker? _searchDebouncer;

  /// Bumped on every search so a slower, older response (other query or other
  /// tab) never overwrites the newest results.
  int _searchSeq = 0;

  /// Tab the current search results belong to.
  int _searchTab = -1;

  // ─── Bid placement ────────────────────────────────────────────
  final isPlacingBid = false.obs;
  final pendingBid = Rxn<PendingBid>();

  // ─── Wishlist ─────────────────────────────────────────────────
  final isTogglingWishlist = <String>{}.obs;

  // ─── Watchlist (separate from wishlist) ───────────────────────
  final isTogglingWatchlist = <String>{}.obs;

  // Legacy fields kept for compat with detail screen
  final vehicles = <VehicleListing>[].obs;
  final pagination = Rx<AuctionPagination>(AuctionPagination.empty());
  final isLoading = true.obs;
  final isLoadingMore = false.obs;
  final errorMessage = ''.obs;
  final currentIndex = 0.obs;
  int _currentPage = 1;
  late final ScrollController scrollController;
  final currentTabIndex = 0.obs;

  @override
  void onInit() {
    super.onInit();
    final startTab = initialTab.clamp(0, 2);
    tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: startTab,
    );
    currentTabIndex.value = startTab;
    scrollController = ScrollController(); // Legacy, kept for compatibility

    // Debounced search - wait 500ms after user stops typing
    _searchDebouncer = debounce(
      searchQuery,
      (query) => _performSearch(query as String),
      time: const Duration(milliseconds: 500),
    );

    searchController.addListener(
      () => searchQuery.value = searchController.text,
    );

    for (int i = 0; i < 3; i++) {
      scrollControllers[i].addListener(() => _onScroll(i));
    }

    tabController.addListener(() {
      if (!tabController.indexIsChanging) {
        if (_banksTab != tabController.index) fetchBanks();
        currentTabIndex.value = tabController.index;
        _loadTab(tabController.index);
        // Search is scoped to the tab: re-run it when the tab changed.
        if (isSearchActive && _searchTab != tabController.index) {
          _performSearch(searchQuery.value);
        }
      }
    });

    _loadTab(startTab); // load the opening tab immediately
    _fetchRegions();
    fetchVehicleTypes();
    fetchCategories();
    fetchBanks();
    loadAllStates(); // Load all states upfront for filter

    WidgetsBinding.instance.addObserver(this);
    _startLivePolling();
  }

  // ── Live bid figures ──────────────────────────────────────────────────────
  // Other people's bids reach this screen only through polling: the outbid push
  // goes just to the outbid user and may not arrive. While the screen is open and
  // the app is in the foreground, the open tab's loaded vehicles are re-read every
  // [livePollInterval] and updated in place (same order, same scroll position,
  // same pages loaded).

  static const livePollInterval = Duration(seconds: 10);

  /// Pages re-read per poll at most (20 vehicles each). Vehicles further down
  /// keep their values until the user scrolls back or pulls to refresh.
  static const _livePollMaxPages = 3;

  Timer? _livePollTimer;
  bool _livePolling = false;

  void _startLivePolling() {
    _livePollTimer?.cancel();
    _livePollTimer = Timer.periodic(livePollInterval, (_) => pollLiveBids());
  }

  void _stopLivePolling() {
    _livePollTimer?.cancel();
    _livePollTimer = null;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startLivePolling();
      pollLiveBids(); // catch up on bids made while the app was in the background
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _stopLivePolling();
    }
  }

  /// Re-reads the open tab's loaded vehicles and swaps in the fresh figures
  /// (highest bid, your bid, next bid, bids left...). Skipped while that tab is
  /// loading or a bid is being placed. Upcoming auctions take no bids yet.
  Future<void> pollLiveBids() async {
    if (_livePolling || isClosed) return;
    final i = tabController.index.clamp(0, 2);
    if (i == 2) return;
    if (_tabLoading[i].value ||
        _tabLoadingMore[i].value ||
        !_tabInitialized[i] ||
        isPlacingBid.value ||
        _chrome.hidden.value) {
      // Busy, or the user is scrolling: try again on the next tick so the
      // refresh never shows (no loader, no rebuild mid-fling).
      return;
    }
    _livePolling = true;
    try {
      final userId =
          await SecureStorageService.to.read(StorageKeys.userId) ?? '';
      final pages = _tabPage[i].clamp(1, _livePollMaxPages);
      final fresh = <VehicleListing>[];
      for (int page = 1; page <= pages; page++) {
        final result = await _service.fetchVehicles(
          userId: userId,
          auctionType: _tabTypes[i],
          auctionId: auctionId,
          vehicleType: vehicleType,
          category: selectedCategory.value ?? '',
          regionId: '',
          stateId: selectedState.value?.stateId ?? '',
          bankName: selectedBank.value ?? '',
          page: page,
        );
        fresh.addAll(result.vehicles);
        if (!result.pagination.hasNext) break;
      }
      // The user switched tab, reloaded or placed a bid meanwhile: drop this poll.
      if (isClosed || tabController.index != i || _tabLoading[i].value) return;
      final merged = mergeLiveVehicles(_tabVehicles[i], fresh);
      if (merged != null) {
        _tabVehicles[i].assignAll(merged);
        if (i == 0) vehicles.assignAll(merged);
      }
      // Search results on this tab get the same in-place update (this branch's
      // search has no silent mode, and re-running it would show its spinner).
      if (isSearchActive) {
        final s = mergeLiveVehicles(searchResults, fresh);
        if (s != null) searchResults.assignAll(s);
      }
    } catch (e) {
      debugPrint('⚠️ [VehicleListing.pollLiveBids] $e');
    } finally {
      _livePolling = false;
    }
  }

  /// [current] with each vehicle replaced by its fresh copy (matched on
  /// vehicle_id); order and vehicles missing from [fresh] are kept, so the list
  /// never jumps. Null when no bid figure changed (nothing to rebuild).
  @visibleForTesting
  static List<VehicleListing>? mergeLiveVehicles(
    List<VehicleListing> current,
    List<VehicleListing> fresh,
  ) {
    final byId = {for (final v in fresh) v.vehicleId: v};
    var changed = false;
    final out = <VehicleListing>[];
    for (final v in current) {
      final n = byId[v.vehicleId];
      if (n != null && _bidFiguresDiffer(v, n)) {
        changed = true;
        out.add(n);
      } else {
        out.add(v);
      }
    }
    return changed ? out : null;
  }

  static bool _bidFiguresDiffer(VehicleListing a, VehicleListing b) =>
      a.currentHighestBid != b.currentHighestBid ||
      a.yourBid != b.yourBid ||
      a.minimumNextBid != b.minimumNextBid ||
      a.bidsReceived != b.bidsReceived ||
      a.bidsLeft != b.bidsLeft ||
      a.currentBid != b.currentBid ||
      a.auctionEndDate != b.auctionEndDate;

  // ── Hide search / filter / bottom nav while the list is scrolling ─────────
  final ScrollChrome _chrome = ScrollChrome();

  /// True while the user is scrolling; the bars come back once it stops.
  RxBool get chromeHidden => _chrome.hidden;

  /// Wire to a NotificationListener around the tab views.
  bool onListScroll(ScrollNotification n) => _chrome.onNotification(n);

  @override
  void onClose() {
    _stopLivePolling();
    WidgetsBinding.instance.removeObserver(this);
    _chrome.dispose();
    _searchDebouncer?.dispose();
    tabController.dispose();
    scrollController.dispose();
    searchController.dispose();
    for (final sc in scrollControllers) sc.dispose();
    super.onClose();
  }

  void _onScrollLegacy() {}

  void _onScroll(int i) {
    final sc = scrollControllers[i];
    if (!sc.hasClients) return;
    final nearBottom = sc.position.pixels >= sc.position.maxScrollExtent - 200;
    if (nearBottom &&
        !_tabLoadingMore[i].value &&
        _tabPagination[i].value.hasNext) {
      _loadMoreTab(i);
    }
  }

  Future<void> _loadTab(int i, {bool refresh = false}) async {
    if (_tabInitialized[i] && !refresh) return;
    _tabLoading[i].value = true;
    _tabError[i].value = '';
    _tabPage[i] = 1;
    try {
      final userId =
          await SecureStorageService.to.read(StorageKeys.userId) ?? '';
      final result = await _service.fetchVehicles(
        userId: userId,
        auctionType: _tabTypes[i],
        auctionId: auctionId,
        vehicleType:
            vehicleType, // Always use the category's vehicle type, not filter
        category: selectedCategory.value ?? '',
        regionId: '', // Region removed
        stateId: selectedState.value?.stateId ?? '',
        cityId: selectedCity.value?['city_id'] ?? '',
        bankName: selectedBank.value ?? '',
        page: 1,
      );
      _tabVehicles[i].assignAll(result.vehicles);
      _tabPagination[i].value = result.pagination;
      _tabInitialized[i] = true;
      // sync legacy fields for tab 0
      if (i == 0) {
        vehicles.assignAll(result.vehicles);
        pagination.value = result.pagination;
      }
    } catch (e, st) {
      debugPrint('❌ [VehicleListing._loadTab($i)] $e\n$st');
      _tabError[i].value = appL10n.aucFailedLoadVehicles;
    } finally {
      _tabLoading[i].value = false;
      isLoading.value = false;
    }
  }

  Future<void> _loadMoreTab(int i) async {
    if (!_tabPagination[i].value.hasNext) return;
    _tabLoadingMore[i].value = true;
    try {
      final userId =
          await SecureStorageService.to.read(StorageKeys.userId) ?? '';
      final nextPage = _tabPage[i] + 1;
      final result = await _service.fetchVehicles(
        userId: userId,
        auctionType: _tabTypes[i],
        auctionId: auctionId,
        vehicleType: vehicleType, // Always use the category's vehicle type
        category: selectedCategory.value ?? '',
        regionId: '', // Region removed
        stateId: selectedState.value?.stateId ?? '',
        cityId: selectedCity.value?['city_id'] ?? '',
        bankName: selectedBank.value ?? '',
        page: nextPage,
      );
      _tabVehicles[i].addAll(result.vehicles);
      _tabPagination[i].value = result.pagination;
      _tabPage[i] = nextPage;
    } catch (_) {
    } finally {
      _tabLoadingMore[i].value = false;
    }
  }

  Future<void> refresh() async {
    await Future.wait([_reloadAll(), _refreshSearch()]);
  }

  /// Reloads the open tab and, while a search is showing, its results too:
  /// the search list is a separate copy, so a bid would otherwise keep showing
  /// the old figures there (typing the same text again does not search again).
  Future<void> silentRefresh() async {
    await Future.wait([
      _loadTab(tabController.index, refresh: true),
      _refreshSearch(),
    ]);
  }

  Future<void> _refreshSearch() async {
    if (isSearchActive) await _performSearch(searchQuery.value, silent: true);
  }

  Future<void> _reloadAll() async {
    for (int i = 0; i < 3; i++) {
      _tabInitialized[i] = false;
    }
    await _loadTab(tabController.index, refresh: true);
  }

  Future<void> _silentRefresh() => silentRefresh();

  // ─── Filter helpers ───────────────────────────────────────────

  void backupCurrentFilters() {
    _backupRegion = selectedRegion.value;
    _backupState = selectedState.value;
    _backupCity = selectedCity.value;
    _backupCities = cities.toList();
    _backupCategory = selectedCategory.value;
    _backupVehicleTypeFilter = selectedVehicleTypeFilter.value;
    _backupBank = selectedBank.value;
  }

  void restoreFilters() {
    selectedRegion.value = _backupRegion;
    selectedState.value = _backupState;
    selectedCity.value = _backupCity;
    cities.assignAll(_backupCities);
    selectedCategory.value = _backupCategory;
    selectedVehicleTypeFilter.value = _backupVehicleTypeFilter;
    selectedBank.value = _backupBank;
  }

  void applyFilters() {
    for (int i = 0; i < 3; i++) _tabInitialized[i] = false;
    _loadTab(tabController.index, refresh: true);
  }

  void resetFiltersWithoutReload() {
    selectedRegion.value = null;
    selectedState.value = null;
    selectedCity.value = null;
    cities.clear();
    selectedCategory.value = null;
    selectedVehicleTypeFilter.value = null;
    selectedBank.value = null;
  }

  /// Picks a state for the filter and reloads its cities (the city choice
  /// belongs to the old state, so it is cleared).
  void onFilterStateSelected(StateByRegionEntity? state) {
    if (state?.stateId == selectedState.value?.stateId) return;
    selectedState.value = state;
    selectedCity.value = null;
    cities.clear();
    if (state != null && state.stateId.isNotEmpty) {
      fetchCities(state.stateId);
    }
  }

  Future<void> fetchCities(String stateId) async {
    isLoadingCities.value = true;
    try {
      final response = await Get.find<NetworkService>().get(
        ApiEndpoints.cities,
        queryParameters: {'state_id': stateId},
      );
      // Ignore a late answer for a state the user has already changed.
      if (selectedState.value?.stateId != stateId) return;
      cities.assignAll(parseCities(response.data));
    } catch (e) {
      debugPrint('❌ [VehicleListing.fetchCities] $e');
    } finally {
      isLoadingCities.value = false;
    }
  }

  /// `{data: {cities: [...]}}`, `{data: [...]}` or a bare list → `{city_id, city_name}`,
  /// skipping rows without an id or name, sorted by name.
  @visibleForTesting
  static List<Map<String, String>> parseCities(dynamic raw) {
    final data = raw is Map ? raw['data'] : raw;
    final list = data is Map ? data['cities'] : data;
    if (list is! List) return [];
    final out = <Map<String, String>>[];
    for (final e in list) {
      if (e is! Map) continue;
      final id = e['city_id']?.toString().trim() ?? '';
      final name = e['city_name']?.toString().trim() ?? '';
      if (id.isEmpty || name.isEmpty) continue;
      out.add({'city_id': id, 'city_name': name});
    }
    out.sort(
      (a, b) => a['city_name']!.toLowerCase().compareTo(
        b['city_name']!.toLowerCase(),
      ),
    );
    return out;
  }

  void resetFilters() {
    resetFiltersWithoutReload();
    for (int i = 0; i < 3; i++) _tabInitialized[i] = false;
    _loadTab(tabController.index, refresh: true);
  }

  Future<void> _fetchRegions() async {
    isLoadingRegions.value = true;
    try {
      final network = Get.find<NetworkService>();
      final response = await network.get(ApiEndpoints.regions);
      final raw = response.data;
      final data = raw is Map ? raw['data'] : null;
      List<dynamic> list = [];
      if (data is Map<String, dynamic>) {
        list =
            data['regions'] as List<dynamic>? ??
            data['data'] as List<dynamic>? ??
            [];
      } else if (data is List) {
        list = data;
      }
      regions.value = list
          .map(
            (e) => RegionEntity(
              regionId: e['region_id']?.toString() ?? '',
              name: e['name']?.toString() ?? '',
            ),
          )
          .toList();
    } catch (_) {
    } finally {
      isLoadingRegions.value = false;
    }
  }

  Future<void> loadAllStates() async {
    if (statesByRegion.isNotEmpty) return;
    isLoadingStatesByRegion.value = true;
    try {
      final network = Get.find<NetworkService>();
      final response = await network.get(ApiEndpoints.states);
      final raw = response.data;
      final data = raw is Map ? raw['data'] : null;
      List<dynamic> list = [];
      if (data is Map<String, dynamic>) {
        list = data['states'] as List<dynamic>? ?? [];
      } else if (data is List) {
        list = data;
      }
      statesByRegion.value = list
          .map(
            (e) => StateByRegionEntity(
              stateId: e['state_id']?.toString() ?? '',
              stateName: e['state_name']?.toString() ?? '',
              regionId: e['region_id']?.toString() ?? '',
            ),
          )
          .toList();
    } catch (_) {
    } finally {
      isLoadingStatesByRegion.value = false;
    }
  }

  void onRegionSelected(RegionEntity? region) {
    selectedRegion.value = region;
    selectedState.value = null;
    statesByRegion.clear();
    if (region != null) _fetchStatesByRegion(region.regionId);
  }

  Future<void> _fetchStatesByRegion(String regionId) async {
    isLoadingStatesByRegion.value = true;
    try {
      final network = Get.find<NetworkService>();
      final response = await network.get(ApiEndpoints.statesByRegion(regionId));
      final data = response.data['data'];
      List<dynamic> list = data is Map
          ? data['states'] as List<dynamic>? ?? []
          : data is List
          ? data
          : [];
      statesByRegion.value = list
          .map(
            (e) => StateByRegionEntity(
              stateId: e['state_id'] as String? ?? '',
              stateName: e['state_name'] as String? ?? '',
              regionId: e['region_id'] as String? ?? '',
            ),
          )
          .toList();
    } catch (_) {
    } finally {
      isLoadingStatesByRegion.value = false;
    }
  }

  Future<void> fetchVehicleTypes() async {
    isLoadingVehicleTypes.value = true;
    try {
      final network = Get.find<NetworkService>();
      final userId =
          await SecureStorageService.to.read(StorageKeys.userId) ?? '';
      final response = await network.post(
        ApiEndpoints.liveAuctionCategoryCounts,
        data: {'user_id': userId},
      );
      final data = response.data['data'];
      if (data is Map && data['categories'] is List) {
        vehicleTypes.value = (data['categories'] as List)
            .cast<Map<String, dynamic>>();
      }
    } catch (e) {
      debugPrint('❌ [VehicleListingController] fetchVehicleTypes error: $e');
    } finally {
      isLoadingVehicleTypes.value = false;
    }
  }

  Future<void> fetchCategories() async {
    isLoadingCategories.value = true;
    try {
      final network = Get.find<NetworkService>();
      // This endpoint is public/open - no authentication required
      debugPrint(
        '📤 [VehicleListingController] Fetching categories from admin API...',
      );
      final response = await network.get(ApiEndpoints.auctionCategoriesList);
      debugPrint(
        '📦 [VehicleListingController] Categories response: ${response.data}',
      );
      debugPrint(
        '📦 [VehicleListingController] Response type: ${response.data.runtimeType}',
      );

      if (response.data is List) {
        debugPrint(
          '✅ Response is a List with ${(response.data as List).length} items',
        );
        categories.value = (response.data as List)
            .map(
              (e) => {
                'value': e['value']?.toString() ?? '',
                'label': e['label']?.toString() ?? '',
              },
            )
            .toList();
        debugPrint(
          '✅ [VehicleListingController] Parsed ${categories.length} categories',
        );
      } else if (response.data is Map) {
        debugPrint('⚠️ Response is a Map, checking for nested data...');
        final data = response.data['data'] ?? response.data['categories'];
        if (data is List) {
          debugPrint(
            '✅ Found list in nested data with ${(data as List).length} items',
          );
          categories.value = (data as List)
              .map(
                (e) => {
                  'value': e['value']?.toString() ?? '',
                  'label': e['label']?.toString() ?? '',
                },
              )
              .toList();
          debugPrint(
            '✅ [VehicleListingController] Parsed ${categories.length} categories',
          );
        }
      }
    } catch (e) {
      debugPrint('❌ [VehicleListingController] fetchCategories error: $e');
    } finally {
      isLoadingCategories.value = false;
    }
  }

  /// Tab the bank list was loaded for (-1 = not loaded yet).
  int _banksTab = -1;
  int _banksSeq = 0;

  /// Bank names for the "Bank Name" dropdown, in the server's order: only the
  /// banks that have vehicles in this category's auctions of the open tab
  /// (e.g. 4 banks live in 4W -> those 4). A bank already picked stays listed.
  Future<void> fetchBanks() async {
    final tab = tabController.index.clamp(0, 2);
    final seq = ++_banksSeq;
    _banksTab = tab;
    isLoadingBanks.value = true;
    try {
      final response = await Get.find<NetworkService>().get(
        ApiEndpoints.auctionBanks,
        queryParameters: {
          'vehicle_type': vehicleType,
          'auction_type': _tabTypes[tab],
        },
      );
      if (seq != _banksSeq) return; // the tab changed again meanwhile
      final names = [...parseBankNames(response.data)];
      final picked = selectedBank.value;
      if (picked != null && !names.contains(picked)) names.add(picked);
      banks.assignAll(names);
    } catch (e) {
      if (seq == _banksSeq) _banksTab = -1; // retry on the next tab change
      debugPrint('❌ [VehicleListingController] fetchBanks error: $e');
    } finally {
      if (seq == _banksSeq) isLoadingBanks.value = false;
    }
  }

  /// `{"data": {"banks": [{"bank_name": ...}]}}` -> names (blank / NIL dropped).
  @visibleForTesting
  static List<String> parseBankNames(Object? body) {
    final data = body is Map ? (body['data'] ?? body) : null;
    final list = data is Map ? data['banks'] : (body is List ? body : null);
    if (list is! List) return const [];
    final names = <String>[];
    for (final item in list) {
      final name = (item is Map ? item['bank_name'] : item)?.toString().trim() ?? '';
      if (name.isEmpty || name.toUpperCase() == 'NIL' || names.contains(name)) continue;
      names.add(name);
    }
    return names;
  }

  // ─── Search / filter ─────────────────────────────────────────

  bool get isSearchActive => searchQuery.value.trim().length >= 2;

  List<VehicleListing> get filteredVehicles {
    // If search is active and we have search results, show those
    if (isSearchActive) {
      return searchResults;
    }
    // Otherwise show current tab vehicles
    final tab = tabController.index.clamp(0, 2);
    return _tabVehicles[tab];
  }

  /// Runs the search for [query] in the open tab. [silent] re-fetches the
  /// current results in the background (after a bid, a bid push or a pull to
  /// refresh): no loader, and on failure the results already shown stay.
  Future<void> _performSearch(String query, {bool silent = false}) async {
    final trimmed = query.trim();

    // Clear search results if query is too short
    if (trimmed.length < 2) {
      _searchSeq++; // drop any search still in flight
      _searchTab = -1;
      searchResults.clear();
      searchError.value = '';
      isSearching.value = false;
      return;
    }

    final seq = ++_searchSeq;
    final tab = tabController.index.clamp(0, 2);
    _searchTab = tab;
    if (!silent) {
      isSearching.value = true;
      searchError.value = '';
    }
    _searchPage = 1;

    try {
      final userId =
          await SecureStorageService.to.read(StorageKeys.userId) ?? '';

      final result = await _service.searchVehicles(
        userId: userId,
        searchQuery: trimmed,
        vehicleType: vehicleType, // Search within current category
        // Only the open tab's auctions: on Live, closed auctions never show.
        auctionType: _tabTypes[tab],
        page: 1,
        limit: 20,
      );
      if (seq != _searchSeq) return; // a newer search is running

      searchResults.assignAll(result.vehicles);
      searchPagination.value = result.pagination;

      searchError.value = result.vehicles.isEmpty
          ? appL10n.aucNoVehiclesFoundMatching(trimmed)
          : '';
    } catch (e, st) {
      if (seq != _searchSeq) return;
      debugPrint('❌ [VehicleListing._performSearch] $e\n$st');
      if (!silent) searchError.value = appL10n.aucSearchFailed;
    } finally {
      if (seq == _searchSeq) isSearching.value = false;
    }
  }

  VehicleListing? get currentVehicle {
    final list = filteredVehicles;
    if (list.isEmpty) return null;
    return list[currentIndex.value.clamp(0, list.length - 1)];
  }

  void goNext() {
    final tab = tabController.index.clamp(0, 2);
    final list = _tabVehicles[tab];
    if (currentIndex.value < list.length - 1) {
      currentIndex.value++;
    }
  }

  void goPrev() {
    if (currentIndex.value > 0) currentIndex.value--;
  }

  // ─── Bid placement ────────────────────────────────────────────

  /// Full bid flow with all validations (see [BidFlow.placeBid]).
  /// Returns an error string on failure, null on success.
  Future<String?> placeBid({
    required VehicleListing vehicle,
    required int bidAmount,
  }) async {
    final error = await BidFlow.placeBid(
      vehicle: vehicle,
      bidAmount: bidAmount,
      repository: _repository,
      onPendingBid: (bid) => pendingBid.value = bid,
      isPlacing: isPlacingBid,
    );
    if (error == null) {
      // Silent background refresh — keeps the current list visible while
      // fetching fresh values (bids_left, bids_received, available_balance).
      _silentRefresh();
    }
    return error;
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

  // ─── Wishlist Toggle ──────────────────────────────────────────

  /// Toggles wishlist status for a vehicle.
  /// Optimistically updates UI, then calls API.
  Future<void> toggleWishlist(VehicleListing vehicle) async {
    if (!GuestSession.requireSignIn()) return; // browsing as guest: ask to sign in
    if (isTogglingWishlist.contains(vehicle.vehicleId)) {
      return; // Prevent double-tap
    }

    isTogglingWishlist.add(vehicle.vehicleId);

    try {
      final userId =
          await SecureStorageService.to.read(StorageKeys.userId) ?? '';
      final token =
          await SecureStorageService.to.read(StorageKeys.authToken) ?? '';

      debugPrint('🔍 [toggleWishlist] userId: $userId');
      debugPrint('🔍 [toggleWishlist] vehicleId: ${vehicle.vehicleId}');
      debugPrint(
        '🔍 [toggleWishlist] token: ${token.isNotEmpty ? '${token.substring(0, 20)}...' : 'EMPTY'}',
      );

      // Call the API
      final network = Get.find<NetworkService>();
      final response = await network.post(
        ApiEndpoints.wishlistToggle,
        data: {'user_id': userId, 'vehicle_id': vehicle.vehicleId},
      );

      // Get the new wishlist state from response
      final data = response.data['data'] as Map<String, dynamic>?;
      final newWishlistState = data?['is_wishlisted'] == true;

      // Update the vehicle in all tabs
      for (int i = 0; i < 3; i++) {
        final index = _tabVehicles[i].indexWhere(
          (v) => v.vehicleId == vehicle.vehicleId,
        );
        if (index != -1) {
          final updatedVehicle = _tabVehicles[i][index].copyWith(
            isWishlisted: newWishlistState,
          );
          _tabVehicles[i][index] = updatedVehicle;
        }
      }
      final si = searchResults.indexWhere((v) => v.vehicleId == vehicle.vehicleId);
      if (si != -1) {
        searchResults[si] = searchResults[si].copyWith(
          isWishlisted: newWishlistState,
        );
      }

      // Show success message
      CustomSnackbar.show(
        message: newWishlistState
            ? appL10n.aucAddedToWishlist
            : appL10n.aucRemovedFromWishlist,
        type: SnackbarType.success,
      );
    } catch (e) {
      debugPrint('❌ [toggleWishlist] Error: $e');
      CustomSnackbar.show(
        message: appL10n.aucFailedUpdateWishlist,
        type: SnackbarType.error,
      );
    } finally {
      isTogglingWishlist.remove(vehicle.vehicleId);
    }
  }

  // ─── Watchlist Toggle ─────────────────────────────────────────

  /// Adds the vehicle to the auction watchlist, or removes it (which also switches its auto-bid off).
  Future<void> toggleWatchlist(VehicleListing vehicle) async {
    if (!GuestSession.requireSignIn()) return; // browsing as guest: ask to sign in
    if (isTogglingWatchlist.contains(vehicle.vehicleId)) return;
    isTogglingWatchlist.add(vehicle.vehicleId);
    try {
      final userId =
          await SecureStorageService.to.read(StorageKeys.userId) ?? '';
      final r = await AutoBidService().toggleWatchlist(
        userId: userId,
        vehicleId: vehicle.vehicleId,
      );
      for (int i = 0; i < 3; i++) {
        final index = _tabVehicles[i].indexWhere(
          (v) => v.vehicleId == vehicle.vehicleId,
        );
        if (index != -1) {
          _tabVehicles[i][index] = _tabVehicles[i][index].copyWith(
            isWatchlisted: r.isWatchlisted,
            isAutoBidEnabled: r.isAutoBidEnabled,
          );
        }
      }
      final si = searchResults.indexWhere((v) => v.vehicleId == vehicle.vehicleId);
      if (si != -1) {
        searchResults[si] = searchResults[si].copyWith(
          isWatchlisted: r.isWatchlisted,
          isAutoBidEnabled: r.isAutoBidEnabled,
        );
      }
      CustomSnackbar.show(
        message: r.isWatchlisted
            ? appL10n.aucAddedToWatchlist
            : appL10n.aucRemovedFromWatchlist,
        type: SnackbarType.success,
      );
    } catch (e) {
      debugPrint('❌ [toggleWatchlist] Error: $e');
      CustomSnackbar.show(
        message: appL10n.aucFailedUpdateWatchlist,
        type: SnackbarType.error,
      );
    } finally {
      isTogglingWatchlist.remove(vehicle.vehicleId);
    }
  }

  // ─── Post-subscription bid revalidation ──────────────────────────────────

  /// Called by [SubscriptionConfirmController] after a successful SUBT002
  /// payment and guard cache refresh.
  ///
  /// Reads the updated Available Buying Limit from [SubscriptionGuardService],
  /// then either auto-submits the pending bid (Case A) or shows an error
  /// and clears the pending bid (Case B).
  Future<void> revalidatePendingBid() async {
    final bid = pendingBid.value;
    if (bid == null) {
      debugPrint('🔵 [revalidatePendingBid] No pending bid — no-op');
      return;
    }
    if (isPlacingBid.value) {
      debugPrint('🔵 [revalidatePendingBid] Already placing bid — skipping');
      return;
    }

    // Get the refreshed limit from the already-reloaded guard cache.
    // Sum all active SUBT002 subscriptions' available balance since a user
    // may have multiple plans active simultaneously.
    final guard = SubscriptionGuardService.to;
    final activeSubs = guard.allActiveSubscriptions(
      SubscriptionTypeCode.auctionBidLimit,
    );
    final newLimit = activeSubs
        .fold<double>(0, (sum, s) => sum + (s.planAvailableBidAmount ?? 0))
        .toInt();

    debugPrint(
      '🔵 [revalidatePendingBid] bidAmount=${bid.bidAmount} newLimit=$newLimit',
    );

    if (bid.bidAmount <= newLimit) {
      // ── Case A: limit now sufficient — auto-submit ──────────────────────
      pendingBid.value = null; // clear BEFORE API call (prevents double-submit)
      isPlacingBid.value = true;
      try {
        final uid =
            await SecureStorageService.to.read(StorageKeys.userId) ?? '';

        // Prefer the live VehicleListing from the loaded list; fall back to
        // the stored auctionId so we can still place the bid even if the list
        // was refreshed and the vehicle is not at the same index.
        final vehicle = vehicles.firstWhereOrNull(
          (v) => v.vehicleId == bid.vehicleId,
        );

        if (vehicle == null) {
          debugPrint('❌ [revalidatePendingBid] Vehicle not found in list');
          CustomSnackbar.show(
            message: appL10n.aucVehicleNotFoundRefresh,
            type: SnackbarType.error,
          );
          return;
        }

        debugPrint(
          '🔵 [revalidatePendingBid] Case A — placing bid: '
          'vehicleId=${bid.vehicleId} auctionId=${bid.auctionId} amount=${bid.bidAmount}',
        );

        await _repository.placeBid(
          userId: uid,
          vehicleId: vehicle.vehicleId,
          auctionId: vehicle.auctionId,
          bidAmount: bid.bidAmount,
        );

        debugPrint('✅ [revalidatePendingBid] Bid placed successfully');

        // Clean up the navigation stack — remove all subscription screens
        Get.until(
          (route) =>
              route.settings.name != AppRoutes.subscription &&
              route.settings.name != AppRoutes.subscriptionConfirm &&
              route.settings.name != AppRoutes.walletPayment,
        );

        CustomSnackbar.show(
          message: appL10n.bidPlacedSuccessfully,
          type: SnackbarType.success,
        );

        // Refresh the vehicle listing. After Get.until() the listing screen
        // is on top and its controller is the registered instance — refresh it.
        // Use a post-frame delay so the route transition has settled first.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (Get.isRegistered<VehicleListingController>()) {
            Get.find<VehicleListingController>().refresh();
          }
        });
      } on BidException catch (e) {
        debugPrint('❌ [revalidatePendingBid] BidException: ${e.message}');
        CustomSnackbar.show(
          message: e.message.isNotEmpty
              ? e.message
              : appL10n.aucBidCouldNotBePlaced,
          type: SnackbarType.error,
        );
      } catch (e) {
        debugPrint('❌ [revalidatePendingBid] Error: $e');
        CustomSnackbar.show(
          message: appL10n.somethingWentWrong,
          type: SnackbarType.error,
        );
      } finally {
        isPlacingBid.value = false;
      }
    } else {
      // ── Case B: still exceeds limit ─────────────────────────────────────
      debugPrint(
        '🔵 [revalidatePendingBid] Case B — bid still exceeds limit '
        '(bid=${bid.bidAmount}, limit=$newLimit)',
      );
      CustomSnackbar.show(
        message: appL10n.aucBidExceedsLimitUpgradeContinue(
          _fmt(bid.bidAmount),
          _fmt(newLimit),
        ),
        type: SnackbarType.error,
      );
      // Keep pendingBid alive — the user will pick a higher-tier plan and
      // the next payment success will re-run revalidatePendingBid() with
      // the updated limit. It is cleared when the subscription screen
      // disposes (user backs out entirely without purchasing).
      Get.back(); // pop subscriptionConfirm, return to subscription screen
    }
  }
}
