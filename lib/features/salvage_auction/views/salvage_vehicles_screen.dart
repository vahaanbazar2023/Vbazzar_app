import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/design_system/templates/app_layout.dart';
import '../../../core/design_system/molecules/retrying_network_image.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../routes/app_routes.dart';
import '../models/salvage_models.dart';
import '../services/salvage_api.dart';
import 'salvage_widgets.dart';

/// The vehicles of one salvage auction, with your bid state on each. Arguments: {'auction': SalvageAuction}.
class SalvageVehiclesScreen extends StatefulWidget {
  final SalvageApi? api;
  final SalvageAuction? auction;

  const SalvageVehiclesScreen({super.key, this.api, this.auction});

  @override
  State<SalvageVehiclesScreen> createState() => _SalvageVehiclesScreenState();
}

class _SalvageVehiclesScreenState extends State<SalvageVehiclesScreen> {
  late final SalvageApi _api = widget.api ?? SalvageApi();
  late final SalvageAuction? _auction =
      widget.auction ??
      (Get.arguments is Map
          ? (Get.arguments as Map)['auction'] as SalvageAuction?
          : null);
  final _items = <SalvageVehicle>[];
  final _search = TextEditingController();
  Timer? _debounce;
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasNext = false;
  int _page = 1;
  double? _bidLimit;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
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
      final res = await _api.vehicles(
        auctionId: _auction?.auctionId,
        search: _search.text,
        page: page,
      );
      if (!mounted) return;
      setState(() {
        if (!more) _items.clear();
        _items.addAll(res.vehicles);
        _page = page;
        _hasNext = res.pagination.hasNext;
        _bidLimit = res.availableBidLimit;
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

  void _onSearch(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), _load);
  }

  Future<void> _open(SalvageVehicle v) async {
    await Get.toNamed(
      AppRoutes.salvageVehicleDetail,
      arguments: {'vehicle': v},
    );
    if (mounted) _load(); // the bid / wishlist may have changed
  }

  Future<void> _toggleWishlist(int i) async {
    final v = _items[i];
    try {
      final on = await _api.toggleWishlist(v.vehicleId);
      if (mounted) setState(() => _items[i] = v.copyWith(isWishlisted: on));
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
    final l = context.l10n;
    return AppLayout(
      title: _auction?.title.isNotEmpty == true
          ? _auction!.title
          : l.insuranceSalvageAuction,
      showBottomNav: false,
      body: Column(
        children: [
          Container(
            color: AppColors.white,
            padding: EdgeInsets.fromLTRB(16.w, 10.h, 16.w, 10.h),
            child: Column(
              children: [
                TextField(
                  controller: _search,
                  onChanged: _onSearch,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: l.salvSearchHint,
                    prefixIcon: const Icon(Icons.search_rounded),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                  ),
                ),
                if (_bidLimit != null) ...[
                  SizedBox(height: 8.h),
                  Row(
                    children: [
                      Icon(
                        Icons.account_balance_wallet_outlined,
                        size: 16.r,
                        color: AppColors.primary,
                      ),
                      SizedBox(width: 6.w),
                      Text(
                        l.salvBidLimit(salvageRupees(_bidLimit)),
                        style: TextStyle(
                          fontFamily: 'Montserrat',
                          fontSize: 12.sp,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (_auction != null) ...[
                        const Spacer(),
                        SalvageCountdown(
                          startAt: _auction.startAt,
                          endAt: _auction.endAt,
                        ),
                      ],
                    ],
                  ),
                ],
              ],
            ),
          ),
          Expanded(child: _body(context)),
        ],
      ),
    );
  }

  Widget _body(BuildContext context) {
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
      return SalvageMessage(
        icon: Icons.car_crash_outlined,
        message: context.l10n.salvNoVehicles,
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.metrics.pixels > n.metrics.maxScrollExtent - 300)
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
            return SalvageVehicleCard(
              vehicle: _items[i],
              onTap: () => _open(_items[i]),
              onWishlist: () => _toggleWishlist(i),
            );
          },
        ),
      ),
    );
  }
}

class SalvageVehicleCard extends StatelessWidget {
  final SalvageVehicle vehicle;
  final VoidCallback onTap;
  final VoidCallback? onWishlist;

  const SalvageVehicleCard({
    super.key,
    required this.vehicle,
    required this.onTap,
    this.onWishlist,
  });

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final v = vehicle;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16.r),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(color: AppColors.grey200),
        ),
        clipBehavior: Clip.antiAlias,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 116.w,
              height: 128.h,
              child: v.images.isEmpty
                  ? Container(
                      color: AppColors.grey100,
                      child: Icon(
                        Icons.car_crash_rounded,
                        size: 36.r,
                        color: AppColors.grey400,
                      ),
                    )
                  : RetryingNetworkImage(url: v.images.first),
            ),
            Expanded(
              child: Padding(
                padding: EdgeInsets.fromLTRB(10.w, 8.h, 6.w, 8.h),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            v.title.isEmpty ? v.vehicleId : v.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: 13.sp,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        if (onWishlist != null)
                          GestureDetector(
                            onTap: onWishlist,
                            child: Icon(
                              v.isWishlisted
                                  ? Icons.favorite_rounded
                                  : Icons.favorite_border_rounded,
                              size: 20.r,
                              color: v.isWishlisted
                                  ? Colors.red
                                  : AppColors.grey500,
                            ),
                          ),
                      ],
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      v.registrationNo,
                      style: TextStyle(
                        fontFamily: 'Montserrat',
                        fontSize: 11.sp,
                        color: AppColors.grey600,
                      ),
                    ),
                    SizedBox(height: 6.h),
                    Wrap(
                      spacing: 6.w,
                      runSpacing: 4.h,
                      children: [
                        if (v.lossType.isNotEmpty)
                          SalvageChip(
                            label: salvageLossLabel(l, v.lossType),
                            color: Colors.deepOrange,
                          ),
                        if (v.hasBid)
                          SalvageChip(
                            label: v.isHighestBidder
                                ? l.salvYouAreHighest
                                : l.salvOutbid,
                            color: v.isHighestBidder
                                ? Colors.green.shade700
                                : Colors.red.shade700,
                          ),
                        if (v.isAutoBidEnabled)
                          SalvageChip(
                            label: l.salvAutoBidOn,
                            color: Colors.blue.shade700,
                            icon: Icons.bolt_rounded,
                          ),
                      ],
                    ),
                    SizedBox(height: 6.h),
                    Text(
                      v.currentHighestBid == null
                          ? l.salvStartPrice(salvageRupees(v.minimumPrice))
                          : l.salvHighestBid(
                              salvageRupees(v.currentHighestBid),
                            ),
                      style: TextStyle(
                        fontFamily: 'Montserrat',
                        fontSize: 12.sp,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                    if (v.hasBid)
                      Text(
                        l.salvYourBid(salvageRupees(v.yourBid)),
                        style: TextStyle(
                          fontFamily: 'Montserrat',
                          fontSize: 11.sp,
                          color: AppColors.grey800,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
