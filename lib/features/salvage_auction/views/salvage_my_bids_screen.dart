import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/design_system/templates/app_layout.dart';
import '../../../core/design_system/tokens/app_spacing.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../routes/app_routes.dart';
import '../../auction/widgets/my_vehicle_card.dart';
import '../../auction/widgets/won_vehicle_card.dart';
import '../models/salvage_models.dart';
import '../services/salvage_actions.dart';
import '../services/salvage_api.dart';
import '../services/salvage_feed.dart';
import 'salvage_widgets.dart';

SalvageVehicle _vehicleOf(SalvageMyBid b) =>
    b.vehicle ?? SalvageVehicle(vehicleId: b.vehicleId, auctionId: b.auctionId);

void _openDetail(SalvageVehicle v) =>
    Get.toNamed(AppRoutes.salvageVehicleDetail, arguments: {'vehicle': v});

Future<void> _openLetter(SalvageActions actions, SalvageMyBid b) async {
  try {
    final url = await actions.api.winningLetterUrl(
      auctionId: b.auctionId,
      vehicleId: b.vehicleId,
    );
    if (url.isEmpty) return;
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  } catch (e) {
    actions.showError(e);
  }
}

/// Salvage bids not yet won and paid, with the same cards as My Bids. Stays open even without the salvage add-on.
class SalvageMyBidsScreen extends StatefulWidget {
  final SalvageApi? api;

  const SalvageMyBidsScreen({super.key, this.api});

  @override
  State<SalvageMyBidsScreen> createState() => _SalvageMyBidsScreenState();
}

class _SalvageMyBidsScreenState extends State<SalvageMyBidsScreen> {
  late final _actions = SalvageActions(widget.api ?? SalvageApi());
  final _search = TextEditingController();
  Timer? _debounce;
  String _query = '';
  late final _feed = SalvageFeed<SalvageMyBid>(
    idOf: (b) => '${b.bidId}',
    dropMissing: true,
    fetch: (page) async {
      final res = await _actions.api.myBids(search: _query, page: page);
      return (items: res.bids, pagination: res.pagination);
    },
  );

  @override
  void initState() {
    super.initState();
    _feed.load();
    _search.addListener(() {
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 400), () {
        final q = _search.text.trim();
        if (q == _query) return;
        _query = q;
        _feed.load();
      });
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _feed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return AppLayout(
      title: l.salvMyBidsTitle,
      headerExtra: Padding(
        padding: EdgeInsets.fromLTRB(16.w, 4.h, 16.w, 4.h),
        child: CustomSearchBar(
          controller: _search,
          hint: l.aucSearchMyBids,
          showGradientBorder: false,
          borderColor: AppColors.grey300,
          height: 40,
        ),
      ),
      body: SalvageFeedView<SalvageMyBid>(
        feed: _feed,
        skeleton: const MyVehicleCardSkeletonList(),
        emptyIcon: Icons.gavel_outlined,
        emptyMessage: l.salvNoBids,
        padding: EdgeInsets.all(AppSpacing.md),
        spacing: AppSpacing.md,
        itemBuilder: (b) => SalvageBidCard(bid: b, actions: _actions),
      ),
    );
  }
}

class SalvageBidCard extends StatelessWidget {
  final SalvageMyBid bid;
  final SalvageActions actions;
  const SalvageBidCard({super.key, required this.bid, required this.actions});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final v = _vehicleOf(bid);
    // Bidding is still open for this vehicle; afterwards the server's bid status decides.
    final open = bid.isInProgress && v.isLive;
    final winning = open ? v.isHighestBidder : bid.isApproved;
    final losing = open
        ? !v.isHighestBidder
        : bid.bidStatus == 'rejected' ||
              (bid.isInProgress && !v.isHighestBidder);
    final (label, color) = switch (bid.bidStatus) {
      'approved' => (
        bid.paymentStatus == 'pending'
            ? l.salvStatusWonPayPending
            : l.salvStatusWon,
        AppColors.success,
      ),
      'rejected' => (l.salvStatusRejected, AppColors.error),
      'backed_out' => (l.salvStatusBackedOut, AppColors.grey600),
      _ =>
        !v.isHighestBidder
            ? (l.aucOutbid, AppColors.error)
            : open
            ? (l.aucWinning, AppColors.success)
            : (l.salvStatusInProgress, AppColors.warning),
    };
    return MyVehicleCard(
      images: v.images,
      vehicleId: v.vehicleId,
      auctionId: bid.auctionId,
      title: v.name,
      subtitle: v.regAndYear,
      endAt: v.endAtIso,
      isClosed: !open,
      isWinning: winning,
      isLosing: losing,
      badge: MyVehicleStatus(label: label, color: color),
      yardName: v.yardName,
      yardLocation: v.yardFullLocation,
      yourBid: (bid.amount ?? 0).round(),
      currentHighestBid: (v.currentHighestBid ?? 0).round(),
      details: salvageDetailPairs(l, v, prices: true),
      remarks: salvageRemarks(v),
      bidsPlaced: bid.bidCount,
      bidsLeft: v.bidsLeft,
      availableBalance: 0,
      minimumNextBid: v.nextBid,
      bidIncrement: v.bidStep,
      closedLabel: open ? salvageClosedLabel(l, v) : null,
      extra: bid.isApproved
          ? Padding(
              padding: EdgeInsets.fromLTRB(12.w, 0, 12.w, 10.h),
              child: _LetterButton(onTap: () => _openLetter(actions, bid)),
            )
          : null,
      onPlaceBid: (amount) => actions.placeBid(v, amount),
      onViewDetails: () => _openDetail(v),
    );
  }
}

/// Salvage vehicles won and paid, with the same cards as My Wins.
class SalvageMyWinsScreen extends StatefulWidget {
  final SalvageApi? api;

  const SalvageMyWinsScreen({super.key, this.api});

  @override
  State<SalvageMyWinsScreen> createState() => _SalvageMyWinsScreenState();
}

class _SalvageMyWinsScreenState extends State<SalvageMyWinsScreen> {
  late final _actions = SalvageActions(widget.api ?? SalvageApi());
  late final _feed = SalvageFeed<SalvageMyBid>(
    idOf: (b) => '${b.bidId}',
    dropMissing: true,
    fetch: (page) async {
      final res = await _actions.api.myBids(wins: true, page: page);
      return (items: res.bids, pagination: res.pagination);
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

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return AppLayout(
      title: l.salvMyWinsTitle,
      body: SalvageFeedView<SalvageMyBid>(
        feed: _feed,
        skeleton: const WonVehicleCardSkeletonList(),
        emptyIcon: Icons.emoji_events_outlined,
        emptyMessage: l.salvNoWins,
        padding: EdgeInsets.all(AppSpacing.md),
        spacing: AppSpacing.md,
        itemBuilder: (b) {
          final v = _vehicleOf(b);
          return WonVehicleCard(
            images: v.images,
            title: [
              v.name,
              v.registrationNo,
            ].where((e) => e.isNotEmpty).join(' - '),
            paymentStatus: switch (b.paymentStatus) {
              'done' => l.profPaid,
              'insurer_approved' => l.spareApproved,
              _ => l.pendingStatus,
            },
            isPaid: b.paymentStatus != 'pending' && b.paymentStatus != 'failed',
            letterSent: b.winningLetterStatus == 'sent',
            winningBid: (b.amount ?? 0).round(),
            onViewDetails: () => _openDetail(v),
            extraAction: _LetterButton(onTap: () => _openLetter(_actions, b)),
          );
        },
      ),
    );
  }
}

class _LetterButton extends StatelessWidget {
  final VoidCallback onTap;
  const _LetterButton({required this.onTap});

  @override
  Widget build(BuildContext context) => GradientButton.outlined(
    text: context.l10n.salvWinningLetter,
    width: double.infinity,
    height: 40.h,
    fontSize: 13.sp,
    onPressed: onTap,
  );
}
