import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/design_system/templates/app_layout.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../routes/app_routes.dart';
import '../models/salvage_models.dart';
import '../services/salvage_api.dart';
import 'salvage_widgets.dart';

/// Insurance salvage auctions, by tab: Live, Upcoming (next 2 days), Closing today, Closed.
class SalvageAuctionsScreen extends StatefulWidget {
  final SalvageApi? api;

  const SalvageAuctionsScreen({super.key, this.api});

  @override
  State<SalvageAuctionsScreen> createState() => _SalvageAuctionsScreenState();
}

class _SalvageAuctionsScreenState extends State<SalvageAuctionsScreen>
    with SingleTickerProviderStateMixin {
  late final SalvageApi _api = widget.api ?? SalvageApi();
  late final TabController _tabs = TabController(
    length: SalvageTab.all.length,
    vsync: this,
  );

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  String _tabLabel(String tab) {
    final l = context.l10n;
    switch (tab) {
      case SalvageTab.live:
        return l.salvTabLive;
      case SalvageTab.upcoming:
        return l.salvTabUpcoming;
      case SalvageTab.closingToday:
        return l.salvTabClosingToday;
      default:
        return l.salvTabClosed;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppLayout(
      title: context.l10n.insuranceSalvageAuction,
      showBottomNav: false,
      actions: [
        IconButton(
          key: const Key('salvageMyBidsButton'),
          tooltip: context.l10n.salvMyBids,
          icon: const Icon(Icons.gavel_rounded, color: AppColors.white),
          onPressed: () => Get.toNamed(AppRoutes.salvageMyBids),
        ),
      ],
      body: Column(
        children: [
          Material(
            color: AppColors.white,
            child: TabBar(
              controller: _tabs,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              labelColor: AppColors.primary,
              unselectedLabelColor: AppColors.grey600,
              indicatorColor: AppColors.primary,
              labelStyle: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 13.sp,
                fontWeight: FontWeight.w600,
              ),
              tabs: [for (final t in SalvageTab.all) Tab(text: _tabLabel(t))],
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabs,
              children: [
                for (final t in SalvageTab.all) _AuctionList(api: _api, tab: t),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AuctionList extends StatefulWidget {
  final SalvageApi api;
  final String tab;

  const _AuctionList({required this.api, required this.tab});

  @override
  State<_AuctionList> createState() => _AuctionListState();
}

class _AuctionListState extends State<_AuctionList>
    with AutomaticKeepAliveClientMixin {
  final _items = <SalvageAuction>[];
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasNext = false;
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
      final res = await widget.api.auctions(tab: widget.tab, page: page);
      if (!mounted) return;
      setState(() {
        if (!more) _items.clear();
        _items.addAll(res.auctions);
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

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_loading) return const Center(child: CircularProgressIndicator());
    final err = _error;
    if (err is SalvageApiException && err.isAccessRequired) {
      return SalvageMessage.locked(context, onUnlocked: _load);
    }
    if (err != null) {
      return SalvageMessage(
        icon: Icons.cloud_off_rounded,
        message: err is SalvageApiException
            ? err.message
            : context.l10n.salvLoadFailed,
        actionLabel: context.l10n.retry,
        onAction: _load,
      );
    }
    if (_items.isEmpty) {
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          children: [
            SizedBox(height: 120.h),
            SalvageMessage(
              icon: Icons.car_crash_outlined,
              message: context.l10n.salvNoAuctions,
            ),
          ],
        ),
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
          itemCount: _items.length + (_loadingMore ? 1 : 0),
          separatorBuilder: (_, __) => SizedBox(height: 12.h),
          itemBuilder: (context, i) {
            if (i >= _items.length) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(12),
                  child: CircularProgressIndicator(),
                ),
              );
            }
            return SalvageAuctionCard(auction: _items[i]);
          },
        ),
      ),
    );
  }
}

class SalvageAuctionCard extends StatelessWidget {
  final SalvageAuction auction;

  const SalvageAuctionCard({super.key, required this.auction});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final a = auction;
    final phaseColor = a.isLive
        ? Colors.green.shade700
        : (a.isUpcoming ? Colors.blue.shade700 : AppColors.grey600);
    final phaseLabel = a.isLive
        ? l.salvTabLive
        : (a.isUpcoming ? l.salvTabUpcoming : l.salvTabClosed);
    return InkWell(
      borderRadius: BorderRadius.circular(16.r),
      onTap: () =>
          Get.toNamed(AppRoutes.salvageVehicles, arguments: {'auction': a}),
      child: Container(
        padding: EdgeInsets.all(14.r),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(color: AppColors.grey200),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                SalvageChip(
                  label: phaseLabel,
                  color: phaseColor,
                  icon: Icons.circle,
                ),
                const Spacer(),
                SalvageCountdown(startAt: a.startAt, endAt: a.endAt),
              ],
            ),
            SizedBox(height: 10.h),
            Text(
              a.title.isEmpty ? a.auctionId : a.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 15.sp,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            SizedBox(height: 8.h),
            Wrap(
              spacing: 14.w,
              runSpacing: 6.h,
              children: [
                if (a.insurerName.isNotEmpty)
                  _IconText(Icons.shield_outlined, a.insurerName),
                if (a.place.isNotEmpty)
                  _IconText(Icons.location_on_outlined, a.place),
                _IconText(
                  Icons.directions_car_outlined,
                  l.salvVehicleCount(a.vehicleCount),
                ),
              ],
            ),
            SizedBox(height: 8.h),
            Text(
              '${salvageDate(a.startAt)}  →  ${salvageDate(a.endAt)}',
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 11.sp,
                color: AppColors.grey600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _IconText extends StatelessWidget {
  final IconData icon;
  final String text;

  const _IconText(this.icon, this.text);

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14.r, color: AppColors.grey600),
        SizedBox(width: 4.w),
        Text(
          text,
          style: TextStyle(
            fontFamily: 'Montserrat',
            fontSize: 12.sp,
            color: AppColors.grey800,
          ),
        ),
      ],
    );
  }
}
