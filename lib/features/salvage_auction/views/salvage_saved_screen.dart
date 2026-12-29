import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/design_system/templates/app_layout.dart';
import '../../../core/design_system/tokens/app_spacing.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../routes/app_routes.dart';
import '../../auction/widgets/auto_bid.dart';
import '../../auction/widgets/my_vehicle_card.dart';
import '../models/salvage_models.dart';
import '../services/salvage_actions.dart';
import '../services/salvage_api.dart';
import '../services/salvage_feed.dart';
import 'salvage_widgets.dart';

/// Salvage watchlist (with the auto-bid switch) or wishlist, with the same cards as the live auction ones.
class SalvageSavedScreen extends StatefulWidget {
  final SalvageApi? api;
  final bool watchlist;

  const SalvageSavedScreen.watchlist({super.key, this.api}) : watchlist = true;
  const SalvageSavedScreen.wishlist({super.key, this.api}) : watchlist = false;

  @override
  State<SalvageSavedScreen> createState() => _SalvageSavedScreenState();
}

class _SalvageSavedScreenState extends State<SalvageSavedScreen> {
  late final _actions = SalvageActions(widget.api ?? SalvageApi());
  final _busy = <String>{};
  int _bidLimit = 0;
  late final _feed = SalvageFeed<SalvageVehicle>(
    idOf: (v) => v.vehicleId,
    dropMissing: true,
    fetch: (page) async {
      final res = await _actions.api.vehicles(
        watchlistedOnly: widget.watchlist,
        wishlistedOnly: !widget.watchlist,
        page: page,
      );
      _bidLimit = (res.availableBidLimit ?? 0).floor();
      return (items: res.vehicles, pagination: res.pagination);
    },
  );

  @override
  void initState() {
    super.initState();
    _feed.load();
  }

  @override
  void dispose() {
    _feed.dispose();
    super.dispose();
  }

  /// Runs [action] once at a time per vehicle.
  Future<void> _run(SalvageVehicle v, Future<void> Function() action) async {
    if (!_busy.add(v.vehicleId)) return;
    setState(() {});
    try {
      await action();
    } finally {
      _busy.remove(v.vehicleId);
      if (mounted) setState(() {});
    }
  }

  Future<void> _remove(SalvageVehicle v) => _run(v, () async {
    final changed = await _actions.toggleWatchlist(v);
    if (changed != null && !changed.isWatchlisted && mounted) {
      _feed.remove(v.vehicleId);
    }
  });

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return AppLayout(
      title: widget.watchlist ? l.salvMyWatchlistTitle : l.salvMyWishlistTitle,
      body: SalvageFeedView<SalvageVehicle>(
        feed: _feed,
        skeleton: const MyVehicleCardSkeletonList(),
        emptyIcon: widget.watchlist
            ? Icons.visibility_outlined
            : Icons.favorite_border_rounded,
        emptyMessage: widget.watchlist
            ? l.aucNoWatchlistItems
            : l.aucNoWishlistItems,
        padding: EdgeInsets.all(AppSpacing.md),
        spacing: AppSpacing.md,
        itemBuilder: _card,
      ),
    );
  }

  Widget _card(SalvageVehicle v) {
    final l = context.l10n;
    final busy = _busy.contains(v.vehicleId);
    return MyVehicleCard(
      images: v.images,
      vehicleId: v.vehicleId,
      auctionId: v.auctionId,
      title: v.name,
      subtitle: v.regAndYear,
      endAt: v.endAtIso,
      isClosed: !v.isLive && !v.isUpcoming,
      isWinning: v.isLive && v.hasBid && v.isHighestBidder,
      isLosing: v.isLive && v.hasBid && !v.isHighestBidder,
      badge: widget.watchlist
          ? WatchingBadge(onRemove: busy ? null : () => _remove(v))
          : const WishlistedBadge(),
      yardName: v.yardName,
      yardLocation: v.yardFullLocation,
      yourBid: (v.yourBid ?? 0).round(),
      currentHighestBid: (v.currentHighestBid ?? 0).round(),
      details: salvageDetailPairs(l, v, prices: true),
      remarks: salvageRemarks(v),
      bidsPlaced: v.yourBidCount,
      bidsLeft: v.bidsLeft,
      availableBalance: _bidLimit,
      minimumNextBid: v.nextBid,
      bidIncrement: v.bidStep,
      closedLabel: v.isUpcoming
          ? l.aucUpcomingBiddingNotStarted
          : salvageClosedLabel(l, v),
      timerOnPhoto: true,
      extra: widget.watchlist && v.isLive
          ? SalvageAutoBidRow(
              vehicle: v,
              busy: busy,
              onChanged: (on) =>
                  _run(v, () => _actions.setAutoBid(context, v, on)),
            )
          : null,
      onPlaceBid: (amount) => _actions.placeBid(v, amount),
      onViewDetails: () => Get.toNamed(
        AppRoutes.salvageVehicleDetail,
        arguments: {'vehicle': v},
      ),
    );
  }
}

/// Auto-bid switch with its status for a salvage vehicle.
class SalvageAutoBidRow extends StatelessWidget {
  final SalvageVehicle vehicle;
  final bool busy;
  final ValueChanged<bool> onChanged;
  const SalvageAutoBidRow({
    super.key,
    required this.vehicle,
    required this.busy,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => AutoBidSwitchRow(
    on: vehicle.isAutoBidEnabled,
    status: vehicle.isAutoBidEnabled
        ? context.l10n.aucAutoBidOnStatus(
            '${vehicle.yourBidCount}',
            '${vehicle.maxBids}',
          )
        : context.l10n.aucAutoBidHint,
    busy: busy,
    onChanged: onChanged,
  );
}
