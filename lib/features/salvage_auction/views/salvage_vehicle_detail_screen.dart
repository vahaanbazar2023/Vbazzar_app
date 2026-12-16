import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/design_system/templates/app_layout.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../routes/app_routes.dart';
import '../../subscription/models/user_subscription.dart';
import '../models/salvage_models.dart';
import '../services/salvage_api.dart';
import 'salvage_widgets.dart';

/// One salvage vehicle: photos, salvage and yard details, and the bid panel (bid, auto-bid, watchlist).
/// Arguments: {'vehicle': SalvageVehicle} or {'vehicle_id': String}.
class SalvageVehicleDetailScreen extends StatefulWidget {
  final SalvageApi? api;
  final SalvageVehicle? vehicle;

  const SalvageVehicleDetailScreen({super.key, this.api, this.vehicle});

  @override
  State<SalvageVehicleDetailScreen> createState() =>
      _SalvageVehicleDetailScreenState();
}

class _SalvageVehicleDetailScreenState
    extends State<SalvageVehicleDetailScreen> {
  late final SalvageApi _api = widget.api ?? SalvageApi();
  SalvageVehicle? _v;
  String _vehicleId = '';
  bool _loading = true;
  bool _busy = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    final args = Get.arguments is Map ? Get.arguments as Map : const {};
    _v = widget.vehicle ?? args['vehicle'] as SalvageVehicle?;
    _vehicleId = _v?.vehicleId ?? '${args['vehicle_id'] ?? ''}';
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _v == null;
      _error = null;
    });
    try {
      final v = await _api.vehicle(_vehicleId);
      if (mounted) setState(() => _v = v);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showError(Object e) {
    if (e is SalvageApiException && e.needsBidLimit) {
      Get.dialog<void>(
        AlertDialog(
          content: Text(e.message),
          actions: [
            TextButton(
              onPressed: () => Get.back(),
              child: Text(context.l10n.cancel),
            ),
            TextButton(
              onPressed: () {
                Get.back();
                Get.toNamed(
                  AppRoutes.subscription,
                  arguments: {
                    'subscription_source': SubscriptionTypeCode.auctionBidLimit,
                    'title': context.l10n.salvIncreaseBidLimit,
                  },
                );
              },
              child: Text(context.l10n.salvIncreaseBidLimit),
            ),
          ],
        ),
      );
      return;
    }
    CustomSnackbar.show(
      message: e is SalvageApiException
          ? e.message
          : context.l10n.salvLoadFailed,
      type: SnackbarType.error,
    );
  }

  Future<void> _bid() async {
    final v = _v;
    if (v == null) return;
    final amount = await Get.dialog<double>(SalvageBidDialog(vehicle: v));
    if (amount == null) return;
    setState(() => _busy = true);
    try {
      final r = await _api.placeBid(
        auctionId: v.auctionId,
        vehicleId: v.vehicleId,
        amount: amount,
      );
      CustomSnackbar.show(
        message: r.auctionExtended
            ? '${r.message}\n${context.l10n.salvAuctionExtended}'
            : r.message,
        type: r.isHighestBidder ? SnackbarType.success : SnackbarType.warning,
      );
      await _load();
    } catch (e) {
      _showError(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _setAutoBid(bool on) async {
    final v = _v;
    if (v == null) return;
    setState(() => _busy = true);
    try {
      final r = await _api.setAutoBid(v.vehicleId, on);
      if (r.result.message.isNotEmpty) {
        CustomSnackbar.show(message: r.result.message, type: SnackbarType.info);
      }
      await _load();
    } catch (e) {
      _showError(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggle({required bool wishlist}) async {
    final v = _v;
    if (v == null) return;
    try {
      if (wishlist) {
        final on = await _api.toggleWishlist(v.vehicleId);
        if (mounted) setState(() => _v = v.copyWith(isWishlisted: on));
      } else {
        final r = await _api.toggleWatchlist(v.vehicleId);
        if (mounted)
          setState(
            () => _v = v.copyWith(
              isWatchlisted: r.watchlisted,
              isAutoBidEnabled: r.autoBid,
            ),
          );
      }
    } catch (e) {
      _showError(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final v = _v;
    return AppLayout(
      title: v?.title.isNotEmpty == true ? v!.title : l.insuranceSalvageAuction,
      showBottomNav: false,
      actions: v == null
          ? null
          : [
              IconButton(
                key: const Key('salvageWishlistButton'),
                onPressed: () => _toggle(wishlist: true),
                icon: Icon(
                  v.isWishlisted
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  color: v.isWishlisted ? Colors.red : AppColors.white,
                ),
              ),
            ],
      body: _content(context),
    );
  }

  Widget _content(BuildContext context) {
    final l = context.l10n;
    if (_loading) return const Center(child: CircularProgressIndicator());
    final err = _error;
    final v = _v;
    if (err is SalvageApiException && err.isAccessRequired)
      return SalvageMessage.locked(context, onUnlocked: _load);
    if (v == null) {
      return SalvageMessage(
        icon: Icons.cloud_off_rounded,
        message: err is SalvageApiException ? err.message : l.salvLoadFailed,
        actionLabel: l.retry,
        onAction: _load,
      );
    }
    final accident = v.accidentDate == null
        ? ''
        : DateFormat('d MMM yyyy').format(v.accidentDate!);
    return Column(
      children: [
        Expanded(
          child: RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 16.h),
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14.r),
                  child: NetworkImageCarousel(
                    imageUrls: v.images,
                    aspectRatio: 16 / 10,
                    placeholderIcon: Icons.car_crash_rounded,
                  ),
                ),
                SizedBox(height: 12.h),
                SalvageSection(
                  title: l.salvSalvageDetails,
                  children: [
                    SalvageFact(
                      l.salvLossType,
                      salvageLossLabel(l, v.lossType),
                    ),
                    SalvageFact(l.salvInsurer, v.insurerName),
                    SalvageFact(l.salvAccidentDate, accident),
                    SalvageFact(l.salvRcStatus, salvageRcLabel(l, v.rcStatus)),
                    SalvageFact(l.salvDrivable, salvageYesNo(l, v.isDrivable)),
                    SalvageFact(
                      l.salvCertificate,
                      salvageYesNo(l, v.salvageCertificateAvailable),
                    ),
                    SalvageFact(l.salvClaimNumber, v.claimNumber),
                    if (v.damageDescription.isNotEmpty)
                      SalvageFact(l.salvDamage, v.damageDescription),
                  ],
                ),
                SalvageSection(
                  title: l.salvVehicleDetails,
                  children: [
                    SalvageFact(l.salvRegistration, v.registrationNo),
                    SalvageFact(l.salvFuel, v.fuelType),
                    SalvageFact(l.salvTransmission, v.transmission),
                    SalvageFact(
                      l.salvKms,
                      v.kilometers == null
                          ? ''
                          : NumberFormat.decimalPattern(
                              'en_IN',
                            ).format(v.kilometers),
                    ),
                    SalvageFact(l.salvRto, v.registeredRto),
                    SalvageFact(
                      l.salvMarketValue,
                      salvageRupees(v.marketValue),
                    ),
                    if (v.remarks.isNotEmpty)
                      SalvageFact(l.salvRemarks, v.remarks),
                  ],
                ),
                SalvageSection(
                  title: l.salvYard,
                  children: [
                    SalvageFact(l.salvYardName, v.yardName),
                    SalvageFact(
                      l.salvYardLocation,
                      [
                        v.yardLocation,
                        v.yardPlace,
                      ].where((e) => e.isNotEmpty).join(', '),
                    ),
                    SalvageFact(l.salvParking, v.parkingCharges),
                    SalvageFact(
                      l.salvContact,
                      [
                        v.contactPersonName,
                        v.contactPersonNumber,
                      ].where((e) => e.isNotEmpty).join(' · '),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        _BidPanel(
          vehicle: v,
          busy: _busy,
          onBid: _bid,
          onAutoBid: _setAutoBid,
          onWatchlist: () => _toggle(wishlist: false),
        ),
      ],
    );
  }
}

class _BidPanel extends StatelessWidget {
  final SalvageVehicle vehicle;
  final bool busy;
  final VoidCallback onBid;
  final ValueChanged<bool> onAutoBid;
  final VoidCallback onWatchlist;

  const _BidPanel({
    required this.vehicle,
    required this.busy,
    required this.onBid,
    required this.onAutoBid,
    required this.onWatchlist,
  });

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final v = vehicle;
    final small = TextStyle(
      fontFamily: 'Montserrat',
      fontSize: 11.sp,
      color: AppColors.grey600,
    );
    final big = TextStyle(
      fontFamily: 'Montserrat',
      fontSize: 15.sp,
      fontWeight: FontWeight.w700,
      color: AppColors.textPrimary,
    );
    return Container(
      padding: EdgeInsets.fromLTRB(
        16.w,
        12.h,
        16.w,
        12.h + MediaQuery.paddingOf(context).bottom,
      ),
      decoration: BoxDecoration(
        color: AppColors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      v.currentHighestBid == null
                          ? l.salvStartPriceLabel
                          : l.salvHighestBidLabel,
                      style: small,
                    ),
                    Text(
                      salvageRupees(v.currentHighestBid ?? v.minimumPrice),
                      style: big,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l.salvYourBidLabel, style: small),
                    Text(
                      salvageRupees(v.yourBid),
                      style: big.copyWith(
                        color: !v.hasBid
                            ? AppColors.textPrimary
                            : (v.isHighestBidder
                                  ? Colors.green.shade700
                                  : Colors.red.shade700),
                      ),
                    ),
                  ],
                ),
              ),
              SalvageCountdown(endAt: v.auctionEndAt),
            ],
          ),
          SizedBox(height: 6.h),
          Row(
            children: [
              Expanded(
                child: Text(
                  l.salvBidsUsed(v.yourBidCount, v.maxBids),
                  style: small,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              GestureDetector(
                key: const Key('salvageWatchlistButton'),
                onTap: onWatchlist,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      v.isWatchlisted
                          ? Icons.visibility_rounded
                          : Icons.visibility_outlined,
                      size: 16.r,
                      color: AppColors.primary,
                    ),
                    SizedBox(width: 4.w),
                    Text(
                      v.isWatchlisted ? l.salvWatching : l.salvWatch,
                      style: small.copyWith(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: 12.w),
              Text(l.salvAutoBid, style: small),
              Transform.scale(
                scale: 0.75,
                child: Switch(
                  key: const Key('salvageAutoBidSwitch'),
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  value: v.isAutoBidEnabled,
                  onChanged: busy || (!v.isLive && !v.isAutoBidEnabled)
                      ? null
                      : onAutoBid,
                ),
              ),
            ],
          ),
          SizedBox(height: 6.h),
          KeyedSubtree(
            key: const Key('salvagePlaceBidButton'),
            child: GradientButton.filled(
              text: !v.isLive
                  ? l.salvBiddingClosed
                  : v.bidsUsedUp
                  ? l.salvNoBidsLeft
                  : l.salvPlaceBidFrom(salvageRupees(v.minimumNextBid)),
              width: double.infinity,
              height: 46.h,
              isLoading: busy,
              onPressed: v.canBid && !busy ? onBid : null,
            ),
          ),
        ],
      ),
    );
  }
}

/// Asks for the bid amount: starts at the minimum next bid, steps by the category's increment.
class SalvageBidDialog extends StatefulWidget {
  final SalvageVehicle vehicle;

  const SalvageBidDialog({super.key, required this.vehicle});

  @override
  State<SalvageBidDialog> createState() => _SalvageBidDialogState();
}

class _SalvageBidDialogState extends State<SalvageBidDialog> {
  late final TextEditingController _amount = TextEditingController(
    text: widget.vehicle.minimumNextBid.toStringAsFixed(0),
  );
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  double get _value => double.tryParse(_amount.text.replaceAll(',', '')) ?? 0;

  void _step(int dir) {
    final inc = widget.vehicle.bidIncrement > 0
        ? widget.vehicle.bidIncrement
        : 500;
    final next = (_value + dir * inc).clamp(
      widget.vehicle.minimumNextBid,
      double.infinity,
    );
    setState(() {
      _amount.text = next.toStringAsFixed(0);
      _error = null;
    });
  }

  void _submit() {
    final min = widget.vehicle.minimumNextBid;
    if (_value < min) {
      setState(() => _error = context.l10n.salvBidAtLeast(salvageRupees(min)));
      return;
    }
    Get.back(result: _value);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final v = widget.vehicle;
    return AlertDialog(
      title: Text(
        l.salvPlaceBid,
        style: TextStyle(
          fontFamily: 'Montserrat',
          fontSize: 16.sp,
          fontWeight: FontWeight.w700,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            v.title,
            style: TextStyle(
              fontFamily: 'Montserrat',
              fontSize: 13.sp,
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: 4.h),
          Text(
            l.salvMinNextBid(salvageRupees(v.minimumNextBid)),
            style: TextStyle(
              fontFamily: 'Montserrat',
              fontSize: 12.sp,
              color: AppColors.grey600,
            ),
          ),
          SizedBox(height: 12.h),
          Row(
            children: [
              IconButton.outlined(
                onPressed: () => _step(-1),
                icon: const Icon(Icons.remove_rounded),
              ),
              SizedBox(width: 6.w),
              Expanded(
                child: TextField(
                  key: const Key('salvageBidAmount'),
                  controller: _amount,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  textAlign: TextAlign.center,
                  onChanged: (_) => setState(() => _error = null),
                  decoration: InputDecoration(
                    prefixText: '₹ ',
                    isDense: true,
                    errorText: _error,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10.r),
                    ),
                  ),
                ),
              ),
              SizedBox(width: 6.w),
              IconButton.outlined(
                onPressed: () => _step(1),
                icon: const Icon(Icons.add_rounded),
              ),
            ],
          ),
          SizedBox(height: 8.h),
          Text(
            l.salvBidNote,
            style: TextStyle(
              fontFamily: 'Montserrat',
              fontSize: 11.sp,
              color: AppColors.grey600,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Get.back(), child: Text(l.cancel)),
        FilledButton(
          key: const Key('salvageBidConfirm'),
          onPressed: _submit,
          child: Text(l.salvConfirmBid),
        ),
      ],
    );
  }
}
