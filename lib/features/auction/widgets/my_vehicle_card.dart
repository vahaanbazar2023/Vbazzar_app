import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/design_system/molecules/timer_badge.dart';
import '../../../core/design_system/organisms/network_image_carousel.dart';
import '../../../core/design_system/tokens/app_spacing.dart';
import '../../../core/extensions/context_extensions.dart';
import '../views/bid_status_style.dart';
import 'vehicle_bid_card.dart' show DetailPair;

/// A vehicle in My Bids (live and salvage auctions) and in the salvage watchlist / wishlist: photo, status, yard and
/// bid figures, "Details", the bid box and "View full details". It only shows what it is given and calls back.
class MyVehicleCard extends StatefulWidget {
  final List<String> images;
  final String vehicleId;
  final String auctionId;
  final String title;
  final String subtitle;

  /// ISO end time for the countdown.
  final String endAt;
  final bool isClosed;
  final bool isWinning;
  final bool isLosing;

  /// The user has a bid on it (without one there is no winning / losing chip).
  final bool hasBid;

  /// Status under the title, e.g. [MyVehicleStatus].
  final Widget badge;
  final String yardName;
  final String yardLocation;
  final int yourBid;
  final int currentHighestBid;
  final List<DetailPair> details;
  final String remarks;
  final int bidsPlaced;
  final int bidsLeft;
  final int availableBalance;
  final int minimumNextBid;
  final int bidIncrement;

  /// Shown in place of the bid box when no bid can be placed though the auction is open.
  final String? closedLabel;

  /// Row above the bid box (auto-bid switch).
  final Widget? extra;

  /// Watchlist / wishlist look: the timer sits on the photo and the card is tinted while winning or losing.
  final bool timerOnPhoto;

  /// Places the bid and tells the user how it went.
  final Future<void> Function(int amount) onPlaceBid;
  final VoidCallback onViewDetails;

  const MyVehicleCard({
    super.key,
    required this.images,
    required this.vehicleId,
    required this.auctionId,
    required this.title,
    required this.subtitle,
    required this.endAt,
    required this.isClosed,
    required this.isWinning,
    required this.isLosing,
    this.hasBid = true,
    required this.badge,
    required this.yardName,
    required this.yardLocation,
    required this.yourBid,
    required this.currentHighestBid,
    this.details = const [],
    this.remarks = '',
    required this.bidsPlaced,
    required this.bidsLeft,
    required this.availableBalance,
    required this.minimumNextBid,
    required this.bidIncrement,
    this.closedLabel,
    this.extra,
    this.timerOnPhoto = false,
    required this.onPlaceBid,
    required this.onViewDetails,
  });

  bool get compactBids => !timerOnPhoto;

  @override
  State<MyVehicleCard> createState() => _MyVehicleCardState();
}

class _MyVehicleCardState extends State<MyVehicleCard> {
  bool _expanded = false;
  bool _isPlacing = false;
  late int _bidAmount;
  late TextEditingController _bidCtrl;

  @override
  void initState() {
    super.initState();
    _bidAmount = widget.minimumNextBid;
    _bidCtrl = TextEditingController(text: _fmt(_bidAmount));
  }

  /// Someone else's bid (or your own) raised the minimum: keep the bid box valid.
  @override
  void didUpdateWidget(covariant MyVehicleCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.minimumNextBid != oldWidget.minimumNextBid &&
        _bidAmount < widget.minimumNextBid) {
      _bidAmount = widget.minimumNextBid;
      _bidCtrl.text = _fmt(_bidAmount);
    }
  }

  @override
  void dispose() {
    _bidCtrl.dispose();
    super.dispose();
  }

  void _decrease() {
    final next = _bidAmount - widget.bidIncrement;
    if (next >= widget.minimumNextBid) {
      setState(() {
        _bidAmount = next;
        _bidCtrl.text = _fmt(_bidAmount);
      });
    }
  }

  void _increase() {
    setState(() {
      _bidAmount += widget.bidIncrement;
      _bidCtrl.text = _fmt(_bidAmount);
    });
  }

  Future<void> _placeBid() async {
    setState(() => _isPlacing = true);
    await widget.onPlaceBid(_bidAmount);
    if (mounted) setState(() => _isPlacing = false);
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

  @override
  Widget build(BuildContext context) {
    final v = widget;
    final isClosed = v.isClosed;
    final isWinning = v.isWinning;
    final isLosing = v.isLosing;
    final showBidChip = v.hasBid && (isWinning || isLosing);

    final cardBorderColor = isWinning
        ? const Color(0xFF2E7D32)
        : isLosing
        ? const Color(0xFFC62828)
        : AppColors.grey200;

    return Container(
      decoration: BoxDecoration(
        // Watchlist / wishlist: whole card tinted green while winning, red while losing.
        color: v.compactBids
            ? Colors.white
            : BidStatusStyle.cardBackground(
                isWinning: isWinning,
                isLosing: isLosing,
              ),
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(
          color: cardBorderColor,
          width: showBidChip ? 1.5 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.07),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ════════════════════════════════════════════════
          // ROW 1: image (171w×99h) + title/timer/status
          // ════════════════════════════════════════════════
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Image
              SizedBox(
                width: 171.w,
                height: 99.h,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Container(
                      color: const Color(0xFFF0F0F0),
                      child: NetworkImageCarousel(
                        imageUrls: v.images,
                        height: 99.h,
                      ),
                    ),
                    if (v.timerOnPhoto && !isClosed)
                      Positioned(
                        top: 4.h,
                        left: 0,
                        child: ExcludeSemantics(
                          child: TimerBadge(endAt: v.endAt, mirrored: true),
                        ),
                      ),
                    // VEH ID bar at bottom
                    Positioned(
                      bottom: 0,
                      left: 0,
                      right: 0,
                      child: Container(
                        color: AppColors.primary,
                        padding: EdgeInsets.symmetric(
                          horizontal: 6.w,
                          vertical: 3.h,
                        ),
                        child: Text(
                          v.vehicleId,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Montserrat',
                            fontSize: 9.sp,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    // Winning/Losing chip — same as auction listing card
                    if (showBidChip)
                      Positioned(
                        // Under the timer when that sits on the photo.
                        top: v.timerOnPhoto && !isClosed ? 28.h : 6.h,
                        left: 6.w,
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 7.w,
                            vertical: 3.h,
                          ),
                          decoration: BoxDecoration(
                            color: isWinning
                                ? const Color(0xFF2E7D32)
                                : const Color(0xFFC62828),
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isWinning
                                    ? Icons.emoji_events_rounded
                                    : Icons.trending_down_rounded,
                                size: 10.r,
                                color: Colors.white,
                              ),
                              SizedBox(width: 3.w),
                              Flexible(
                                child: Text(
                                  isWinning
                                      ? context.l10n.aucWinning
                                      : context.l10n.aucLosing,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: 'Montserrat',
                                    fontSize: 9.sp,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    // Closed overlay — top-right
                    if (isClosed)
                      Positioned(
                        top: 6.h,
                        right: 6.w,
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 7.w,
                            vertical: 3.h,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.65),
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                          child: Text(
                            context.l10n.closedBadge,
                            style: TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: 9.sp,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              // Right panel
              Expanded(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(12.w, 10.h, 12.w, 10.h),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Make + Model
                      Text(
                        v.title,
                        style: TextStyle(
                          fontFamily: 'Montserrat',
                          fontSize: 13.sp,
                          fontWeight: FontWeight.w600,
                          color: AppColors.black,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      SizedBox(height: 2.h),
                      // Reg No · Year
                      if (v.subtitle.isNotEmpty)
                        Text(
                          v.subtitle,
                          style: TextStyle(
                            fontFamily: 'Montserrat',
                            fontSize: 11.sp,
                            color: AppColors.grey600,
                          ),
                        ),
                      SizedBox(height: 6.h),
                      // Timer or Closed
                      if (!v.timerOnPhoto) ...[
                        if (!isClosed)
                          TimerBadge(endAt: v.endAt)
                        else
                          Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: 8.w,
                              vertical: 3.h,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.grey200,
                              borderRadius: BorderRadius.circular(4.r),
                            ),
                            child: Text(
                              context.l10n.auctionClosed,
                              style: TextStyle(
                                fontFamily: 'Montserrat',
                                fontSize: 9.sp,
                                fontWeight: FontWeight.w600,
                                color: AppColors.grey600,
                              ),
                            ),
                          ),
                        SizedBox(height: 6.h),
                      ],
                      v.badge,
                    ],
                  ),
                ),
              ),
            ],
          ),

          // ════════════════════════════════════════════════
          // ROW 2: always-visible 2-col grid
          // Yard Name | Yard Location  /  Auction ID | Vehicle ID
          // ════════════════════════════════════════════════
          Padding(
            padding: EdgeInsets.fromLTRB(12.w, 10.h, 12.w, 0),
            child: Column(
              children: [
                if (!_expanded) ...[
                  _GRow(
                    context.l10n.yard_name,
                    v.yardName,
                    context.l10n.yard_location,
                    v.yardLocation,
                    single: true,
                  ),
                  SizedBox(height: 6.h),
                ],
                _GRow(
                  context.l10n.auction_id,
                  v.auctionId,
                  context.l10n.vehicle_id,
                  v.vehicleId,
                  single: true,
                ),
                SizedBox(height: 6.h),
                // Always-visible bid summary
                _GRow(
                  context.l10n.your_bid,
                  v.yourBid > 0 ? '₹ ${_fmt(v.yourBid)}' : '₹ 0',
                  context.l10n.aucHighestBid,
                  v.currentHighestBid > 0
                      ? '₹ ${_fmt(v.currentHighestBid)}'
                      : context.l10n.aucNoBids,
                ),
              ],
            ),
          ),

          // ════════════════════════════════════════════════
          // EXPANDED DETAILS
          // ════════════════════════════════════════════════
          if (_expanded)
            Padding(
              padding: EdgeInsets.fromLTRB(12.w, 6.h, 12.w, 0),
              child: Column(
                children: [
                  for (final (label1, value1, label2, value2) in v.details)
                    _OptRow(label1, value1, label2, value2),
                  if (v.remarks.isNotEmpty)
                    Padding(
                      padding: EdgeInsets.only(bottom: 6.h),
                      child: _GCell(
                        label: context.l10n.remarks,
                        value: v.remarks,
                      ),
                    ),
                  // Bid placed + count info
                  SizedBox(height: 4.h),
                  _GRow(
                    context.l10n.aucBidsPlaced,
                    v.bidsPlaced.toString(),
                    context.l10n.bids_left,
                    v.bidsLeft.toString(),
                  ),
                  SizedBox(height: 4.h),
                  if (v.availableBalance > 0)
                    Container(
                      width: double.infinity,
                      padding: EdgeInsets.symmetric(
                        horizontal: 12.w,
                        vertical: 8.h,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.grey100,
                        borderRadius: BorderRadius.circular(8.r),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(
                            child: Text(
                              '${context.l10n.availableBuyingLimit}: ',
                              style: TextStyle(
                                fontFamily: 'Montserrat',
                                fontSize: 12.sp,
                                color: AppColors.grey600,
                              ),
                            ),
                          ),
                          Text(
                            '₹ ${_fmt(v.availableBalance)}',
                            style: TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: 12.sp,
                              fontWeight: FontWeight.w600,
                              color: AppColors.black,
                            ),
                          ),
                        ],
                      ),
                    ),
                  SizedBox(height: 4.h),
                ],
              ),
            ),

          // ════════════════════════════════════════════════
          // Details / See Less toggle
          // ════════════════════════════════════════════════
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
            child: GestureDetector(
              onTap: () => setState(() => _expanded = !_expanded),
              child: Row(
                children: [
                  Expanded(
                    child: Divider(color: AppColors.grey300, thickness: 1),
                  ),
                  SizedBox(width: 8.w),
                  Flexible(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            _expanded
                                ? context.l10n.aucSeeLess
                                : context.l10n.aucDetails,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: 11.sp,
                              fontWeight: FontWeight.w600,
                              color: AppColors.grey700,
                            ),
                          ),
                        ),
                        SizedBox(width: 4.w),
                        Icon(
                          _expanded
                              ? Icons.keyboard_arrow_up_rounded
                              : Icons.keyboard_arrow_down_rounded,
                          size: 16.r,
                          color: AppColors.grey700,
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: Divider(color: AppColors.grey300, thickness: 1),
                  ),
                ],
              ),
            ),
          ),

          if (v.extra != null) v.extra!,

          // ════════════════════════════════════════════════
          // BID ROW (active) or CLOSED bar
          // ════════════════════════════════════════════════
          Padding(
            padding: EdgeInsets.fromLTRB(12.w, 0, 12.w, 12.h),
            child: isClosed || v.closedLabel != null
                ? Container(
                    width: double.infinity,
                    constraints: BoxConstraints(minHeight: 42.h),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.grey200,
                      borderRadius: BorderRadius.circular(8.r),
                    ),
                    child: Text(
                      v.closedLabel ?? context.l10n.auctionClosed,
                      style: TextStyle(
                        fontFamily: 'Montserrat',
                        fontWeight: FontWeight.w600,
                        fontSize: 13.sp,
                        color: AppColors.grey600,
                      ),
                    ),
                  )
                : Row(
                    children: [
                      // [- ₹ amount +]
                      Expanded(
                        child: Container(
                          height: 42.h,
                          decoration: BoxDecoration(
                            border: Border.all(color: AppColors.grey300),
                            borderRadius: BorderRadius.circular(8.r),
                          ),
                          child: Row(
                            children: [
                              SizedBox(width: 4.w),
                              GestureDetector(
                                onTap: _decrease,
                                behavior: HitTestBehavior.opaque,
                                child: Container(
                                  width: 30.r,
                                  height: 30.h,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: AppColors.grey400,
                                    ),
                                  ),
                                  child: Icon(
                                    Icons.remove_rounded,
                                    size: 18.r,
                                    color: AppColors.grey700,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: TextField(
                                  controller: _bidCtrl,
                                  keyboardType: TextInputType.number,
                                  textAlign: TextAlign.center,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                  onChanged: (raw) {
                                    final parsed = int.tryParse(
                                      raw.replaceAll(',', ''),
                                    );
                                    if (parsed != null) _bidAmount = parsed;
                                  },
                                  style: TextStyle(
                                    fontFamily: 'Montserrat',
                                    fontSize: 14.sp,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.black,
                                  ),
                                  decoration: InputDecoration(
                                    prefixText: '₹  ',
                                    prefixStyle: TextStyle(
                                      fontFamily: 'Montserrat',
                                      fontSize: 14.sp,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.black,
                                    ),
                                    border: InputBorder.none,
                                    enabledBorder: InputBorder.none,
                                    focusedBorder: InputBorder.none,
                                    isDense: true,
                                    contentPadding: EdgeInsets.zero,
                                  ),
                                ),
                              ),
                              GestureDetector(
                                onTap: _increase,
                                behavior: HitTestBehavior.opaque,
                                child: Container(
                                  width: 30.r,
                                  height: 30.h,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: AppColors.grey400,
                                    ),
                                  ),
                                  child: Icon(
                                    Icons.add_rounded,
                                    size: 18.r,
                                    color: AppColors.grey700,
                                  ),
                                ),
                              ),
                              SizedBox(width: 4.w),
                            ],
                          ),
                        ),
                      ),
                      SizedBox(width: 10.w),
                      // PLACE BID
                      Flexible(
                        child: GestureDetector(
                          onTap: _isPlacing ? null : _placeBid,
                          child: Container(
                            constraints: BoxConstraints(
                              minHeight: v.compactBids ? 32.h : 42.h,
                            ),
                            padding: EdgeInsets.symmetric(horizontal: 18.w),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: _isPlacing
                                    ? [
                                        const Color(0xFFAA5555),
                                        const Color(0xFF884444),
                                      ]
                                    : [
                                        AppColors.ctaGradientStart,
                                        AppColors.ctaGradientEnd,
                                      ],
                              ),
                              borderRadius: BorderRadius.circular(
                                v.compactBids ? 16.r : 8.r,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: _isPlacing
                                ? SizedBox(
                                    width: 16.r,
                                    height: 16.r,
                                    child: const CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2,
                                    ),
                                  )
                                : FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      context.l10n.placeBid.toUpperCase(),
                                      maxLines: 1,
                                      style: TextStyle(
                                        fontFamily: 'Montserrat',
                                        fontSize: 13.sp,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                  ),
                          ),
                        ),
                      ),
                    ],
                  ),
          ),

          // View Details button
          Padding(
            padding: EdgeInsets.only(left: 12.w, right: 12.w, bottom: 12.h),
            child: GestureDetector(
              onTap: () => v.onViewDetails(),
              child: Container(
                width: double.infinity,
                padding: EdgeInsets.symmetric(vertical: 10.h),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.08),
                  border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.3),
                    width: 1,
                  ),
                  borderRadius: BorderRadius.circular(16.r),
                ),
                child: Text(
                  context.l10n.aucViewFullDetails,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 12.sp,
                    color: AppColors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Eye badge of a watchlist card: tap to take the vehicle off the watchlist.
class WatchingBadge extends StatelessWidget {
  final VoidCallback? onRemove;
  const WatchingBadge({super.key, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: context.l10n.aucWatching,
      child: InkWell(
        onTap: onRemove,
        borderRadius: BorderRadius.circular(4.r),
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(4.r),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.visibility_rounded,
                size: 12.r,
                color: AppColors.primary,
              ),
              SizedBox(width: 4.w),
              Text(
                context.l10n.aucWatching,
                style: TextStyle(
                  fontFamily: 'Montserrat',
                  fontSize: 9.sp,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary,
                ),
              ),
              SizedBox(width: 2.w),
              Icon(Icons.close_rounded, size: 11.r, color: AppColors.primary),
            ],
          ),
        ),
      ),
    );
  }
}

/// Heart badge of a wishlist card.
class WishlistedBadge extends StatelessWidget {
  const WishlistedBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(4.r),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [Icon(Icons.favorite, size: 12.r, color: AppColors.error)],
      ),
    );
  }
}

/// Small coloured status under the title of a [MyVehicleCard].
class MyVehicleStatus extends StatelessWidget {
  final String label;
  final Color color;
  const MyVehicleStatus({super.key, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(4.r),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: 'Montserrat',
          fontSize: 10.sp,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

class _GRow extends StatelessWidget {
  final String l1, v1, l2, v2;
  final bool single;
  const _GRow(this.l1, this.v1, this.l2, this.v2, {this.single = false});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _GCell(label: l1, value: v1, singleLine: single),
        ),
        SizedBox(width: 6.w),
        if (l2.isNotEmpty)
          Expanded(
            child: _GCell(label: l2, value: v2, singleLine: single),
          )
        else
          const Expanded(child: SizedBox()),
      ],
    );
  }
}

class _OptRow extends StatelessWidget {
  final String l1, v1, l2, v2;
  const _OptRow(this.l1, this.v1, this.l2, this.v2);

  static bool _empty(String v) {
    final t = v.trim();
    return t.isEmpty ||
        t == '—' ||
        t == '-' ||
        t == '0' ||
        t == '0.0' ||
        t == '0.00';
  }

  @override
  Widget build(BuildContext context) {
    if (_empty(v1) && (l2.isEmpty || _empty(v2)))
      return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.only(bottom: 6.h),
      child: Row(
        children: [
          if (!_empty(v1))
            Expanded(
              child: _GCell(label: l1, value: v1),
            )
          else
            const Expanded(child: SizedBox()),
          SizedBox(width: 6.w),
          if (l2.isNotEmpty && !_empty(v2))
            Expanded(
              child: _GCell(label: l2, value: v2),
            )
          else
            const Expanded(child: SizedBox()),
        ],
      ),
    );
  }
}

class _GCell extends StatelessWidget {
  final String label;
  final String value;
  final bool singleLine;
  const _GCell({
    required this.label,
    required this.value,
    this.singleLine = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 6.h),
      decoration: BoxDecoration(
        color: AppColors.grey50,
        borderRadius: BorderRadius.circular(6.r),
        border: Border.all(color: AppColors.grey200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Montserrat',
              fontSize: 9.sp,
              color: AppColors.grey500,
              fontWeight: FontWeight.w500,
            ),
          ),
          SizedBox(height: 1.h),
          Text(
            value.isNotEmpty ? value : '—',
            style: TextStyle(
              fontFamily: 'Montserrat',
              fontSize: 11.sp,
              fontWeight: FontWeight.w600,
              color: AppColors.grey800,
            ),
            maxLines: singleLine ? 1 : 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

/// Loading skeleton: mirrors [MyVehicleCard].
class MyVehicleCardSkeletonList extends StatelessWidget {
  const MyVehicleCardSkeletonList({super.key});

  @override
  Widget build(BuildContext context) {
    return SkeletonList(
      count: 4,
      spacing: AppSpacing.md,
      padding: EdgeInsets.all(AppSpacing.md),
      itemBuilder: (_, __) => const _BidCardSkeleton(),
    );
  }
}

class _BidCardSkeleton extends StatelessWidget {
  const _BidCardSkeleton();

  Widget _cellRow() => Row(
    children: [
      Expanded(child: SkeletonBox(height: 40.h, radius: 6)),
      SizedBox(width: 6.w),
      Expanded(child: SkeletonBox(height: 40.h, radius: 6)),
    ],
  );

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: AppColors.grey200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.07),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: AppShimmer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonBox(width: 171.w, height: 99.h, radius: 0),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(12.w, 10.h, 12.w, 10.h),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SkeletonBox(width: 120.w, height: 14.h),
                        SizedBox(height: 4.h),
                        SkeletonBox(width: 95.w, height: 11.h),
                        SizedBox(height: 6.h),
                        SkeletonBox(width: 100.w, height: 20.h, radius: 0),
                        SizedBox(height: 6.h),
                        SkeletonBox(width: 60.w, height: 18.h, radius: 4),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(12.w, 10.h, 12.w, 0),
              child: Column(
                children: [
                  _cellRow(),
                  SizedBox(height: 6.h),
                  _cellRow(),
                  SizedBox(height: 6.h),
                  _cellRow(),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
              child: Row(
                children: [
                  Expanded(
                    child: Divider(color: AppColors.grey300, thickness: 1),
                  ),
                  SizedBox(width: 8.w),
                  SkeletonBox(width: 64.w, height: 12.h),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: Divider(color: AppColors.grey300, thickness: 1),
                  ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(12.w, 0, 12.w, 12.h),
              child: Row(
                children: [
                  Expanded(child: SkeletonBox(height: 42.h, radius: 8)),
                  SizedBox(width: 10.w),
                  SkeletonBox(width: 110.w, height: 32.h, radius: 16),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.only(left: 12.w, right: 12.w, bottom: 12.h),
              child: SkeletonBox(height: 36.h, radius: 16),
            ),
          ],
        ),
      ),
    );
  }
}
