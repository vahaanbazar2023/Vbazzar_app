import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../core/constants/app_assets.dart';
import '../../../core/design_system/templates/app_layout.dart';
import '../../../core/design_system/tokens/app_spacing.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/network/endpoints/api_endpoints.dart';
import '../../../core/utils/scroll_chrome.dart';
import '../../../routes/app_routes.dart';
import '../../app_tour/screen_tour.dart';
import '../../auction/views/auction_activity_fab.dart';
import '../../auction/widgets/auction_filter_sheet.dart';
import '../../auction/widgets/auction_list_header.dart';
import '../../auction/widgets/vehicle_bid_card.dart';
import '../models/salvage_models.dart';
import '../services/salvage_actions.dart';
import '../services/salvage_api.dart';
import '../services/salvage_feed.dart';
import '../services/salvage_filters.dart';
import 'salvage_widgets.dart';

/// Salvage vehicles of one category, the same screen as the live auction vehicle list: search, filters, Live / Closing
/// today / Upcoming, and bidding on the card. Arguments: {'vehicleType': '4w', 'auctionTitle': 'Four Wheeler'}.
class SalvageVehiclesScreen extends StatefulWidget {
  final SalvageApi? api;

  /// Category code; taken from the route arguments when null.
  final String? vehicleType;

  const SalvageVehiclesScreen({super.key, this.api, this.vehicleType});

  @override
  State<SalvageVehiclesScreen> createState() => _SalvageVehiclesScreenState();
}

class _SalvageVehiclesScreenState extends State<SalvageVehiclesScreen>
    with SingleTickerProviderStateMixin {
  static const _tabNames = [
    SalvageTab.live,
    SalvageTab.closingToday,
    SalvageTab.upcoming,
  ];

  late final SalvageApi _api = widget.api ?? SalvageApi();
  late final _actions = SalvageActions(_api);
  late final _tabs = TabController(length: _tabNames.length, vsync: this);
  late final List<SalvageFeed<SalvageVehicle>> _feeds;
  final _chrome = ScrollChrome();
  final _search = TextEditingController();
  Timer? _debounce;

  /// Search text the lists are for, and the text each tab was last loaded with (null = never).
  String _query = '';
  final _loadedQuery = List<String?>.filled(_tabNames.length, null);
  int? _bidLimit;
  late final Map _args = Get.arguments is Map ? Get.arguments as Map : const {};
  late final String _vehicleType =
      widget.vehicleType ?? '${_args['vehicleType'] ?? ''}';
  late final _filters = SalvageFilters(
    vehicleType: _vehicleType,
    tab: () => _tabNames[_tabs.index],
    onApply: _reload,
  );

  @override
  void initState() {
    super.initState();
    _feeds = [
      for (var i = 0; i < _tabNames.length; i++)
        SalvageFeed<SalvageVehicle>(
          idOf: (v) => v.vehicleId,
          fetch: (page) => _fetch(i, page),
          // Upcoming auctions take no bids yet.
          pollWhen: _tabNames[i] == SalvageTab.upcoming
              ? null
              : () =>
                    mounted &&
                    _tabs.index == i &&
                    !_chrome.hidden.value && // not mid-scroll
                    (ModalRoute.of(context)?.isCurrent ?? true),
        ),
    ];
    _tabs.addListener(() {
      if (_tabs.indexIsChanging) return;
      _loadTab();
      _filters.fetchInsurers();
    });
    _search.addListener(_onSearch);
    _loadTab();
    _filters.load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _chrome.dispose();
    _tabs.dispose();
    for (final f in _feeds) {
      f.dispose();
    }
    super.dispose();
  }

  Future<({List<SalvageVehicle> items, SalvagePagination pagination})> _fetch(
    int tab,
    int page,
  ) async {
    final res = await _api.vehicles(
      tab: _tabNames[tab],
      search: _query,
      vehicleType: _vehicleType,
      lossType: _filters.selectedCategory.value,
      state: _filters.selectedState.value?.stateName,
      city: _filters.selectedCity.value?['city_name'],
      insurerName: _filters.selectedBank.value,
      page: page,
    );
    _bidLimit = (res.availableBidLimit ?? 0).floor();
    return (items: res.vehicles, pagination: res.pagination);
  }

  /// Loads the open tab the first time, and again when the search changed since.
  void _loadTab() {
    final i = _tabs.index;
    if (_loadedQuery[i] == _query) return;
    _loadedQuery[i] = _query;
    _feeds[i].load();
  }

  /// Filters changed: every tab is loaded again when it is opened.
  void _reload() {
    _loadedQuery.fillRange(0, _loadedQuery.length, null);
    _loadTab();
  }

  void _onSearch() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      final text = _search.text.trim();
      final q = text.length < 2 ? '' : text;
      if (q == _query) return;
      _query = q;
      _loadTab();
    });
  }

  Future<void> _toggle(
    SalvageVehicle v,
    Future<SalvageVehicle?> Function(SalvageVehicle) action,
  ) async {
    final changed = await action(v);
    if (changed == null || !mounted) return;
    for (final f in _feeds) {
      f.update(
        v.vehicleId,
        (e) => e.copyWith(
          isWishlisted: changed.isWishlisted,
          isWatchlisted: changed.isWatchlisted,
          isAutoBidEnabled: changed.isAutoBidEnabled,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final title = '${_args['auctionTitle'] ?? ''}';
    return AuctionListingTour(
      child: AppLayout(
        title: title.isEmpty ? l.insuranceSalvageAuction : title,
        showBottomNav: false,
        headerExtra: AuctionListHeader(
          searchController: _search,
          hidden: _chrome.hidden,
          tabController: _tabs,
          onFilter: () => AuctionFilterSheet.show(
            context,
            _filters,
            kind: (
              label: l.salvLossType,
              all: l.salvAllLossTypes,
              icon: Icons.car_crash_outlined,
            ),
            seller: (
              label: l.salvInsurer,
              all: l.salvAllInsurers,
              icon: Icons.shield_outlined,
            ),
          ),
        ),
        body: Stack(
          fit: StackFit.expand,
          children: [
            NotificationListener<ScrollNotification>(
              onNotification: _chrome.onNotification,
              child: TabBarView(
                controller: _tabs,
                children: [
                  for (var i = 0; i < _tabNames.length; i++)
                    SalvageFeedView<SalvageVehicle>(
                      feed: _feeds[i],
                      skeleton: VehicleBidCardSkeletonList(
                        isUpcoming: _tabNames[i] == SalvageTab.upcoming,
                      ),
                      emptyIcon: Icons.gavel_outlined,
                      emptyMessage: l.noVehiclesFound,
                      padding: EdgeInsets.fromLTRB(
                        AppSpacing.md,
                        AppSpacing.s,
                        AppSpacing.md,
                        AppLayout.listBottomPadding(context),
                      ),
                      spacing: AppSpacing.s,
                      itemBuilder: (v) => TourAnchor(
                        id: 'aucListCard',
                        child: SalvageVehicleCard(
                          vehicle: v,
                          availableBidLimit: _bidLimit ?? 0,
                          onWishlist: () => _toggle(v, _actions.toggleWishlist),
                          onWatchlist: () =>
                              _toggle(v, _actions.toggleWatchlist),
                          onPlaceBid: (amount) => _actions.placeBid(v, amount),
                          onOpen: () => Get.toNamed(
                            AppRoutes.salvageVehicleDetail,
                            arguments: {'vehicle': v},
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Positioned(
              right: 16,
              bottom:
                  MediaQuery.paddingOf(context).bottom + AppLayout.fabBottom,
              child: AuctionActivityFab(
                items: _activities(context),
                download: () => (
                  auctionId: _feeds[_tabs.index].items.firstOrNull?.auctionId,
                  endpoint: ApiEndpoints.salvageVehicleExcelDownload,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static List<AuctionActivity> _activities(BuildContext context) => [
    (
      label: context.l10n.myWins,
      iconAsset: AppAssets.subIconStar,
      iconData: null,
      route: AppRoutes.salvageMyWins,
    ),
    (
      label: context.l10n.myBids,
      iconAsset: AppAssets.subIconBidLimit,
      iconData: null,
      route: AppRoutes.salvageMyBids,
    ),
    (
      label: context.l10n.aucWatchlist,
      iconAsset: null,
      iconData: Icons.visibility_rounded,
      route: AppRoutes.salvageWatchlist,
    ),
    (
      label: context.l10n.aucWishlist,
      iconAsset: null,
      iconData: Icons.favorite_rounded,
      route: AppRoutes.salvageWishlist,
    ),
    (
      label: context.l10n.download_listing,
      iconAsset: null,
      iconData: Icons.download_rounded,
      route: '', // Empty route triggers download
    ),
    (
      label: context.l10n.initiateRefund,
      iconAsset: AppAssets.subIconPending,
      iconData: null,
      route: AppRoutes.initiateRefund,
    ),
  ];
}

/// The live auction vehicle card, filled with a salvage vehicle: the insurer takes the bank's place and the salvage
/// details are under "See more".
class SalvageVehicleCard extends StatelessWidget {
  final SalvageVehicle vehicle;
  final int availableBidLimit;
  final VoidCallback onWishlist;
  final VoidCallback onWatchlist;
  final Future<void> Function(int amount) onPlaceBid;
  final VoidCallback? onOpen;

  const SalvageVehicleCard({
    super.key,
    required this.vehicle,
    this.availableBidLimit = 0,
    required this.onWishlist,
    required this.onWatchlist,
    required this.onPlaceBid,
    this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final v = vehicle;
    return VehicleBidCard(
      images: v.images,
      endAt: v.endAtIso,
      title: v.name,
      subtitle: v.regAndYear,
      sellerName: v.insurerName,
      sellerIcon: Icons.shield_outlined,
      details: salvageDetailPairs(l, v),
      remarks: salvageRemarks(v),
      availableBalance: availableBidLimit,
      yourBid: (v.yourBid ?? 0).round(),
      isWinning: v.isHighestBidder,
      currentHighestBid: v.currentHighestBid?.round(),
      minimumPrice: v.startPrice,
      minimumNextBid: v.nextBid,
      bidIncrement: v.bidStep,
      bidsLeft: v.bidsLeft,
      bidsReceived: v.bidderCount,
      bidsReceivedLabel: l.salvBidders,
      isUpcoming: v.isUpcoming,
      closedLabel: salvageClosedLabel(l, v),
      isWishlisted: v.isWishlisted,
      isWatchlisted: v.isWatchlisted,
      onWishlist: onWishlist,
      onWatchlist: onWatchlist,
      onOpen: onOpen,
      onShare: () => shareSalvageVehicle(v),
      onPlaceBid: onPlaceBid,
      footer: salvageReportBox(
        v,
        margin: EdgeInsets.fromLTRB(10.w, 0, 10.w, 10.h),
      ),
    );
  }
}
