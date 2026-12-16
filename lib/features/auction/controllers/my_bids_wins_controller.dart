import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/network/network_service.dart';
import '../../../core/network/endpoints/api_endpoints.dart';
import '../../../core/storage/secure_storage_service.dart';
import '../../../core/storage/storage_keys.dart';
import '../../../core/design_system/molecules/custom_snackbar.dart';
import '../../../features/subscription/services/subscription_guard_service.dart';
import '../../../features/subscription/models/user_subscription.dart';
import '../../../routes/app_routes.dart';
import '../models/my_bids_wins_models.dart';
import '../models/pending_bid.dart';
import '../models/vehicle_listing.dart';
import '../domain/entities/bid_entity.dart';
import '../data/repositories/auction_repository_impl.dart';
import '../domain/repositories/auction_repository.dart';
import '../../../core/extensions/context_extensions.dart';
import '../services/bid_flow.dart';
import '../widgets/bid_confirm_dialog.dart';

// ─────────────────────────────────────────────────────────────────────────────
// My Bids Controller
// ─────────────────────────────────────────────────────────────────────────────

class MyBidsController extends GetxController {
  final bids = <MyBidItem>[].obs;
  final isLoading = true.obs;
  final isLoadingMore = false.obs;
  final errorMessage = RxnString();
  final pagination = Rx<BidsWinsPagination>(BidsWinsPagination.empty());
  final isPlacingBid = false.obs;

  /// Holds the bid the user attempted before being redirected to SUBT002.
  /// Null means no pending bid. Cleared before any auto-submission.
  final pendingBid = Rxn<PendingBid>();

  final scrollController = ScrollController();
  static const _limit = 20;

  // ─── Search ───────────────────────────────────────────────────
  /// Search box: make, model, registration, vehicle ID or auction title.
  /// Sent to the API as `search` (every bid is searched, not just loaded ones)
  /// and also applied to the loaded list, so it works with an older backend too.
  final searchController = TextEditingController();
  final searchQuery = ''.obs;
  Worker? _searchDebouncer;

  /// Bumped on every list load so a slower, older response never overwrites
  /// the results for the newest search text.
  int _loadSeq = 0;

  String get _search => searchQuery.value.trim();

  /// Bids to show: the loaded ones matching the search box.
  List<MyBidItem> get visibleBids =>
      bids.where((b) => matchesSearch(b, _search)).toList();

  @visibleForTesting
  static bool matchesSearch(MyBidItem b, String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    final v = b.vehicleDetails;
    return [
      v.make,
      v.model,
      '${v.make} ${v.model}',
      v.registrationNo,
      b.vehicleId,
      b.auctionTitle,
    ].any((f) => f.toLowerCase().contains(q));
  }

  @override
  void onInit() {
    super.onInit();
    scrollController.addListener(_onScroll);
    searchController.addListener(
      () => searchQuery.value = searchController.text,
    );
    _searchDebouncer = debounce(
      searchQuery,
      (_) => _load(silent: true),
      time: const Duration(milliseconds: 400),
    );
    _load();
  }

  @override
  void onClose() {
    _searchDebouncer?.dispose();
    searchController.dispose();
    scrollController.dispose();
    super.onClose();
  }

  void clearSearch() => searchController.clear();

  void _onScroll() {
    if (!scrollController.hasClients) return;
    final near =
        scrollController.position.pixels >=
        scrollController.position.maxScrollExtent - 200;
    if (near && !isLoadingMore.value && pagination.value.hasNext) {
      _loadMore();
    }
  }

  @visibleForTesting
  static Map<String, dynamic> requestBody(String uid, int page, String search) =>
      {
        'user_id': uid,
        'page': page,
        'limit': _limit,
        // Sent only while searching, so the normal request is unchanged.
        if (search.trim().isNotEmpty) 'search': search.trim(),
      };

  /// [silent]: a search reload keeps the current list on screen (no skeleton)
  /// until the new results arrive.
  Future<void> _load({bool refresh = false, bool silent = false}) async {
    final seq = ++_loadSeq;
    if (!silent) isLoading.value = true;
    errorMessage.value = null;
    try {
      final uid = await SecureStorageService.to.read(StorageKeys.userId) ?? '';
      final response = await NetworkService.to.post(
        ApiEndpoints.myBidsPaginated,
        data: requestBody(uid, 1, _search),
      );
      if (seq != _loadSeq) return; // newer search text meanwhile
      _parse(response.data, replace: true);
    } catch (e, st) {
      if (seq != _loadSeq) return;
      if (silent) return; // keep the list that is showing
      errorMessage.value = appL10n.aucFailedLoadBids;
      debugPrint('❌ MyBidsController._load: $e\n$st');
    } finally {
      if (seq == _loadSeq) isLoading.value = false;
    }
  }

  Future<void> _loadMore() async {
    if (!pagination.value.hasNext) return;
    isLoadingMore.value = true;
    final seq = _loadSeq;
    try {
      final uid = await SecureStorageService.to.read(StorageKeys.userId) ?? '';
      final nextPage = pagination.value.currentPage + 1;
      final response = await NetworkService.to.post(
        ApiEndpoints.myBidsPaginated,
        data: requestBody(uid, nextPage, _search),
      );
      if (seq != _loadSeq) return; // the search changed: this page is stale
      _parse(response.data, replace: false);
    } catch (_) {
      // silent
    } finally {
      isLoadingMore.value = false;
    }
  }

  void _parse(dynamic raw, {required bool replace}) {
    if (raw is! Map<String, dynamic>) return;
    final data = raw['data'] as Map<String, dynamic>? ?? {};
    final rawBids = data['bids'] as List<dynamic>? ?? [];
    final pg = data['pagination'] as Map<String, dynamic>?;
    final items = rawBids
        .map((e) => MyBidItem.fromJson(e as Map<String, dynamic>))
        .toList();
    if (replace) {
      bids.assignAll(items);
    } else {
      bids.addAll(items);
    }
    if (pg != null) pagination.value = BidsWinsPagination.fromJson(pg);
  }

  Future<void> refresh() => _load(refresh: true);

  /// Full bid flow with all validations.
  /// Returns '__navigated__' if navigated to subscription screen.
  /// Returns [BidFlow.cancelled] if the user did not confirm.
  /// Returns null on success, error string on failure.
  Future<String?> placeBid({
    required MyBidItem bidItem,
    required int bidAmount,
    Future<bool> Function(int amount)? confirm,
  }) async {
    debugPrint(
      '🔵 [MyBidsController.placeBid] START amount=$bidAmount '
      'minPrice=${bidItem.minimumPrice} highestBid=${bidItem.currentHighestBid}',
    );

    // 1. Validate >= minimum price
    if (bidAmount < bidItem.minimumPrice) {
      return appL10n.aucMinimumBid(_fmt(bidItem.minimumPrice));
    }

    // 2. Validate > current highest bid
    final highest = bidItem.currentHighestBid ?? bidItem.yourBid;
    if (highest > 0 && bidAmount <= highest) {
      return appL10n.aucMustBeHigherThanCurrentBid;
    }

    // 2b. Ask the user to confirm the amount (figures + words)
    if (!await (confirm ?? showBidConfirmDialog)(bidAmount)) {
      return BidFlow.cancelled;
    }

    // 3. Check SUBT002 (bid limit subscription)
    final guard = SubscriptionGuardService.to;
    debugPrint('🔵 [MyBidsController.placeBid] Step 3: checking SUBT002...');
    await guard.ensureLoaded();
    final hasBidLimit = guard.hasActiveSubscription(
      SubscriptionTypeCode.auctionBidLimit,
    );
    debugPrint(
      '🔵 [MyBidsController.placeBid] Step 3: hasBidLimit=$hasBidLimit',
    );
    if (!hasBidLimit) {
      debugPrint(
        '🔵 [MyBidsController.placeBid] Navigating to SUBT002 (no plan)',
      );
      pendingBid.value = PendingBid(
        vehicleId: bidItem.vehicleId,
        auctionId: bidItem.auctionId,
        bidAmount: bidAmount,
      );
      CustomSnackbar.show(
        message: appL10n.aucBidLimitSubscriptionRequired,
        type: SnackbarType.error,
      );
      Get.toNamed(
        AppRoutes.subscription,
        arguments: {
          'subscription_source': SubscriptionTypeCode.auctionBidLimit,
          'title': appL10n.aucBidLimitPlanRequired,
          'subtitle': appL10n.aucBidLimitPlanRequiredSubtitle,
        },
      );
      return '__navigated__';
    }

    // 4. Check available balance (bid limit from subscription)
    final activeSubs = guard.allActiveSubscriptions(
      SubscriptionTypeCode.auctionBidLimit,
    );
    final availableBalance = activeSubs
        .fold<double>(0, (sum, s) => sum + (s.planAvailableBidAmount ?? 0))
        .toInt();

    debugPrint(
      '🔵 [MyBidsController.placeBid] Step 4: availableBalance=$availableBalance',
    );
    if (availableBalance <= 0 || bidAmount > availableBalance) {
      debugPrint(
        '🔵 [MyBidsController.placeBid] Navigating to SUBT002 (limit exceeded)',
      );
      pendingBid.value = PendingBid(
        vehicleId: bidItem.vehicleId,
        auctionId: bidItem.auctionId,
        bidAmount: bidAmount,
      );
      CustomSnackbar.show(
        message: availableBalance <= 0
            ? appL10n.aucBuyingLimitZeroUpgrade
            : appL10n.aucBidExceedsLimitUpgradeHigher(
                _fmt(bidAmount),
                _fmt(availableBalance),
              ),
        type: SnackbarType.error,
      );
      Get.toNamed(
        AppRoutes.subscription,
        arguments: {
          'subscription_source': SubscriptionTypeCode.auctionBidLimit,
          'title': appL10n.aucBidLimitExceeded,
          'subtitle': availableBalance <= 0
              ? appL10n.aucNoBuyingLimitUpgrade
              : appL10n.aucBuyingLimitUpgradeHigher(_fmt(availableBalance)),
        },
      );
      return '__navigated__';
    }

    // 5. Place bid via repository
    isPlacingBid.value = true;
    debugPrint(
      '🔵 [MyBidsController.placeBid] Calling API: '
      'vehicleId=${bidItem.vehicleId} auctionId=${bidItem.auctionId} amount=$bidAmount',
    );
    try {
      final uid = await SecureStorageService.to.read(StorageKeys.userId) ?? '';
      final repo = AuctionRepositoryImpl();
      await repo.placeBid(
        userId: uid,
        vehicleId: bidItem.vehicleId,
        auctionId: bidItem.auctionId,
        bidAmount: bidAmount,
      );
      debugPrint('✅ [MyBidsController.placeBid] Success');
      CustomSnackbar.show(
        message: appL10n.bidPlacedSuccessfully,
        type: SnackbarType.success,
      );
      // Refresh list so new bid amounts show
      _load();
      return null;
    } on BidException catch (e) {
      debugPrint('❌ [MyBidsController.placeBid] BidException: ${e.message}');
      if (e.message.toLowerCase().contains('higher') ||
          e.code == 'BID_TOO_LOW') {
        return appL10n.aucBidMustBeHigherThanHighest;
      }
      return e.message;
    } catch (e) {
      debugPrint('❌ [MyBidsController.placeBid] Error: $e');
      return appL10n.somethingWentWrong;
    } finally {
      isPlacingBid.value = false;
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
      debugPrint(
        '🔵 [MyBidsController.revalidatePendingBid] No pending bid — no-op',
      );
      return;
    }
    if (isPlacingBid.value) {
      debugPrint(
        '🔵 [MyBidsController.revalidatePendingBid] Already placing bid — skipping',
      );
      return;
    }

    // Get the refreshed limit from the already-reloaded guard cache.
    final guard = SubscriptionGuardService.to;
    final activeSubs = guard.allActiveSubscriptions(
      SubscriptionTypeCode.auctionBidLimit,
    );
    final newLimit = activeSubs
        .fold<double>(0, (sum, s) => sum + (s.planAvailableBidAmount ?? 0))
        .toInt();

    debugPrint(
      '🔵 [MyBidsController.revalidatePendingBid] bidAmount=${bid.bidAmount} newLimit=$newLimit',
    );

    if (bid.bidAmount <= newLimit) {
      // ── Case A: limit now sufficient — auto-submit ──────────────────────
      pendingBid.value = null; // clear BEFORE API call (prevents double-submit)
      isPlacingBid.value = true;
      try {
        final uid =
            await SecureStorageService.to.read(StorageKeys.userId) ?? '';

        // Find the bid item in our list
        final bidItem = bids.firstWhereOrNull(
          (b) => b.vehicleId == bid.vehicleId,
        );

        if (bidItem == null) {
          debugPrint(
            '❌ [MyBidsController.revalidatePendingBid] Bid item not found in list',
          );
          CustomSnackbar.show(
            message: appL10n.aucVehicleNotFoundRefresh,
            type: SnackbarType.error,
          );
          return;
        }

        debugPrint(
          '🔵 [MyBidsController.revalidatePendingBid] Case A — placing bid: '
          'vehicleId=${bid.vehicleId} auctionId=${bid.auctionId} amount=${bid.bidAmount}',
        );

        final repo = AuctionRepositoryImpl();
        await repo.placeBid(
          userId: uid,
          vehicleId: bid.vehicleId,
          auctionId: bid.auctionId,
          bidAmount: bid.bidAmount,
        );

        debugPrint(
          '✅ [MyBidsController.revalidatePendingBid] Bid placed successfully',
        );

        // Clean up the navigation stack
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

        // Refresh the bids list
        _load();
      } on BidException catch (e) {
        debugPrint(
          '❌ [MyBidsController.revalidatePendingBid] BidException: ${e.message}',
        );
        CustomSnackbar.show(
          message: e.message.isNotEmpty
              ? e.message
              : appL10n.aucBidCouldNotBePlaced,
          type: SnackbarType.error,
        );
      } catch (e) {
        debugPrint('❌ [MyBidsController.revalidatePendingBid] Error: $e');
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
        '🔵 [MyBidsController.revalidatePendingBid] Case B — bid still exceeds limit '
        '(bid=${bid.bidAmount}, limit=$newLimit)',
      );
      CustomSnackbar.show(
        message: appL10n.aucBidExceedsLimitUpgradeContinue(
          _fmt(bid.bidAmount),
          _fmt(newLimit),
        ),
        type: SnackbarType.error,
      );
      // Keep pendingBid alive for next attempt
      Get.back();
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
// My Wins Controller
// ─────────────────────────────────────────────────────────────────────────────

class MyWinsController extends GetxController {
  final wins = <MyWinItem>[].obs;
  final isLoading = true.obs;
  final isLoadingMore = false.obs;
  final errorMessage = RxnString();
  final pagination = Rx<BidsWinsPagination>(BidsWinsPagination.empty());

  final scrollController = ScrollController();
  static const _limit = 20;

  @override
  void onInit() {
    super.onInit();
    scrollController.addListener(_onScroll);
    _load();
  }

  @override
  void onClose() {
    scrollController.dispose();
    super.onClose();
  }

  void _onScroll() {
    if (!scrollController.hasClients) return;
    final near =
        scrollController.position.pixels >=
        scrollController.position.maxScrollExtent - 200;
    if (near && !isLoadingMore.value && pagination.value.hasNext) {
      _loadMore();
    }
  }

  Future<void> _load({bool refresh = false}) async {
    isLoading.value = true;
    errorMessage.value = null;
    try {
      final uid = await SecureStorageService.to.read(StorageKeys.userId) ?? '';
      final response = await NetworkService.to.post(
        ApiEndpoints.myWinsPaginated,
        data: {'user_id': uid, 'page': 1, 'limit': _limit},
      );
      _parse(response.data, replace: true);
    } catch (e) {
      errorMessage.value = appL10n.aucFailedLoadWins;
      debugPrint('❌ MyWinsController: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _loadMore() async {
    if (!pagination.value.hasNext) return;
    isLoadingMore.value = true;
    try {
      final uid = await SecureStorageService.to.read(StorageKeys.userId) ?? '';
      final nextPage = pagination.value.currentPage + 1;
      final response = await NetworkService.to.post(
        ApiEndpoints.myWinsPaginated,
        data: {'user_id': uid, 'page': nextPage, 'limit': _limit},
      );
      _parse(response.data, replace: false);
    } catch (_) {
      // silent
    } finally {
      isLoadingMore.value = false;
    }
  }

  void _parse(dynamic raw, {required bool replace}) {
    if (raw is! Map<String, dynamic>) return;
    final data = raw['data'] as Map<String, dynamic>? ?? {};
    final rawWins = data['wins'] as List<dynamic>? ?? [];
    final pg = data['pagination'] as Map<String, dynamic>?;
    final items = rawWins
        .map((e) => MyWinItem.fromJson(e as Map<String, dynamic>))
        .toList();
    if (replace) {
      wins.assignAll(items);
    } else {
      wins.addAll(items);
    }
    if (pg != null) pagination.value = BidsWinsPagination.fromJson(pg);
  }

  Future<void> refresh() => _load(refresh: true);
}
