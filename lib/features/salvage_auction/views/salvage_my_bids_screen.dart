import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/design_system/templates/app_layout.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../routes/app_routes.dart';
import '../models/salvage_models.dart';
import '../services/salvage_api.dart';
import 'salvage_widgets.dart';

/// My salvage bids (not yet won and paid) and My salvage wins. These stay open even without the salvage add-on.
class SalvageMyBidsScreen extends StatelessWidget {
  final SalvageApi? api;

  const SalvageMyBidsScreen({super.key, this.api});

  @override
  Widget build(BuildContext context) {
    final a = api ?? SalvageApi();
    final l = context.l10n;
    return DefaultTabController(
      length: 2,
      child: AppLayout(
        title: l.salvMyBidsTitle,
        showBottomNav: false,
        body: Column(
          children: [
            Material(
              color: AppColors.white,
              child: TabBar(
                labelColor: AppColors.primary,
                unselectedLabelColor: AppColors.grey600,
                indicatorColor: AppColors.primary,
                labelStyle: TextStyle(
                  fontFamily: 'Montserrat',
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w600,
                ),
                tabs: [
                  Tab(text: l.salvMyBids),
                  Tab(text: l.salvMyWins),
                ],
              ),
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _BidList(api: a, wins: false),
                  _BidList(api: a, wins: true),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BidList extends StatefulWidget {
  final SalvageApi api;
  final bool wins;

  const _BidList({required this.api, required this.wins});

  @override
  State<_BidList> createState() => _BidListState();
}

class _BidListState extends State<_BidList> with AutomaticKeepAliveClientMixin {
  final _items = <SalvageMyBid>[];
  bool _loading = true;
  bool _hasNext = false;
  bool _loadingMore = false;
  int _page = 1;
  Object? _error;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool more = false}) async {
    if (more) {
      if (_loadingMore || !_hasNext) return;
      setState(() => _loadingMore = true);
    } else {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final page = more ? _page + 1 : 1;
      final res = await widget.api.myBids(wins: widget.wins, page: page);
      if (!mounted) return;
      setState(() {
        if (!more) _items.clear();
        _items.addAll(res.bids);
        _page = page;
        _hasNext = res.pagination.hasNext;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
      }
    }
  }

  Future<void> _letter(SalvageMyBid b) async {
    try {
      final url = await widget.api.winningLetterUrl(
        auctionId: b.auctionId,
        vehicleId: b.vehicleId,
      );
      if (url.isEmpty) return;
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } on SalvageApiException catch (e) {
      CustomSnackbar.show(message: e.message, type: SnackbarType.error);
    } catch (_) {
      CustomSnackbar.show(
        message: context.l10n.salvLoadFailed,
        type: SnackbarType.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l = context.l10n;
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return SalvageMessage(
        icon: Icons.cloud_off_rounded,
        message: _error is SalvageApiException
            ? (_error as SalvageApiException).message
            : l.salvLoadFailed,
        actionLabel: l.retry,
        onAction: _load,
      );
    }
    if (_items.isEmpty) {
      return SalvageMessage(
        icon: Icons.gavel_rounded,
        message: widget.wins ? l.salvNoWins : l.salvNoBids,
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.metrics.pixels > n.metrics.maxScrollExtent - 200)
            _load(more: true);
          return false;
        },
        child: ListView.separated(
          padding: EdgeInsets.fromLTRB(
            16.w,
            12.h,
            16.w,
            AppLayout.listBottomPadding(context),
          ),
          itemCount: _items.length,
          separatorBuilder: (_, __) => SizedBox(height: 12.h),
          itemBuilder: (context, i) =>
              _BidCard(bid: _items[i], onLetter: () => _letter(_items[i])),
        ),
      ),
    );
  }
}

class _BidCard extends StatelessWidget {
  final SalvageMyBid bid;
  final VoidCallback onLetter;

  const _BidCard({required this.bid, required this.onLetter});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final v = bid.vehicle;
    final (label, color) = switch (bid.bidStatus) {
      'approved' => (
        bid.paymentStatus == 'pending'
            ? l.salvStatusWonPayPending
            : l.salvStatusWon,
        Colors.green.shade700,
      ),
      'rejected' => (l.salvStatusRejected, Colors.red.shade700),
      'backed_out' => (l.salvStatusBackedOut, AppColors.grey600),
      _ => (
        v == null
            ? l.salvStatusInProgress
            : (v.isHighestBidder ? l.salvYouAreHighest : l.salvOutbid),
        v == null || v.isHighestBidder
            ? Colors.blue.shade700
            : Colors.red.shade700,
      ),
    };
    return InkWell(
      borderRadius: BorderRadius.circular(14.r),
      onTap: v == null || bid.bidStatus != 'in_progress'
          ? null
          : () => Get.toNamed(
              AppRoutes.salvageVehicleDetail,
              arguments: {'vehicle_id': bid.vehicleId},
            ),
      child: Container(
        padding: EdgeInsets.all(12.r),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(14.r),
          border: Border.all(color: AppColors.grey200),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    v?.title.isNotEmpty == true ? v!.title : bid.vehicleId,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Montserrat',
                      fontSize: 13.sp,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                SalvageChip(label: label, color: color),
              ],
            ),
            SizedBox(height: 4.h),
            Text(
              [
                v?.registrationNo ?? '',
                v?.insurerName ?? '',
              ].where((e) => e.isNotEmpty).join(' · '),
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 11.sp,
                color: AppColors.grey600,
              ),
            ),
            SizedBox(height: 6.h),
            Row(
              children: [
                Text(
                  l.salvYourBid(salvageRupees(bid.amount)),
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
                const Spacer(),
                Text(
                  salvageDate(bid.bidTime),
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 11.sp,
                    color: AppColors.grey600,
                  ),
                ),
              ],
            ),
            if (bid.isApproved) ...[
              SizedBox(height: 8.h),
              OutlinedButton.icon(
                onPressed: onLetter,
                icon: const Icon(Icons.description_outlined, size: 18),
                label: Text(l.salvWinningLetter),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
