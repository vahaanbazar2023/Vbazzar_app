import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/design_system/molecules/share_circle_button.dart';
import '../../../core/design_system/molecules/timer_badge.dart';
import '../../../core/design_system/organisms/network_image_carousel.dart';
import '../../../core/design_system/tokens/app_spacing.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../app_tour/screen_tour.dart';
import '../views/bid_status_style.dart';

/// Two label / value pairs shown side by side in a card's details.
typedef DetailPair = (
  String label1,
  String value1,
  String label2,
  String value2,
);

/// A vehicle in an auction list with bidding on the card: photo and timer, "See more" details, the bid box and the
/// heart / watch buttons. Used by live auctions and salvage auctions, so both always look the same. It only shows
/// what it is given and calls back; it knows nothing about either kind of auction.
class VehicleBidCard extends StatefulWidget {
  final List<String> images;

  /// ISO end time for the countdown.
  final String endAt;
  final String title;
  final String subtitle;

  /// Bank or insurer selling the vehicle ("" = not shown).
  final String sellerName;
  final IconData sellerIcon;
  final List<DetailPair> details;
  final String remarks;
  final int availableBalance;
  final int yourBid;

  /// The user's bid is the highest (only looked at when they have one).
  final bool isWinning;
  final int? currentHighestBid;
  final int minimumPrice;
  final int minimumNextBid;
  final int bidIncrement;
  final int bidsLeft;
  final int bidsReceived;
  final String? bidsReceivedLabel;
  final bool isUpcoming;

  /// Shown in place of the bid box when no bid can be placed.
  final String? closedLabel;
  final bool isWishlisted;
  final bool isWatchlisted;
  final VoidCallback onWishlist;
  final VoidCallback onWatchlist;
  final Future<void> Function()? onShare;

  /// Tap on the vehicle name: opens its page.
  final VoidCallback? onOpen;

  /// Places the bid and tells the user how it went.
  final Future<void> Function(int amount) onPlaceBid;

  /// Small button at the end of the details (gate pass).
  final Widget? detailsFooter;

  /// Strip under the bid box (vehicle report).
  final Widget? footer;

  const VehicleBidCard({
    super.key,
    required this.images,
    required this.endAt,
    required this.title,
    required this.subtitle,
    this.sellerName = '',
    this.sellerIcon = Icons.account_balance_outlined,
    this.details = const [],
    this.remarks = '',
    required this.availableBalance,
    required this.yourBid,
    required this.isWinning,
    required this.currentHighestBid,
    required this.minimumPrice,
    required this.minimumNextBid,
    required this.bidIncrement,
    required this.bidsLeft,
    required this.bidsReceived,
    this.bidsReceivedLabel,
    this.isUpcoming = false,
    this.closedLabel,
    required this.isWishlisted,
    required this.isWatchlisted,
    required this.onWishlist,
    required this.onWatchlist,
    this.onShare,
    this.onOpen,
    required this.onPlaceBid,
    this.detailsFooter,
    this.footer,
  });

  @override
  State<VehicleBidCard> createState() => _VehicleBidCardState();
}

class _VehicleBidCardState extends State<VehicleBidCard> {
  bool _expanded = false;
  bool _isPlacingBid = false;
  late int _bidAmount;
  late TextEditingController _bidController;
  final FocusNode _bidFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _bidAmount = widget.minimumNextBid;
    _bidController = TextEditingController(text: _fmt(_bidAmount));
  }

  /// Fresh figures arrived (live poll, push, own bid). If someone else's bid
  /// raised the minimum next bid above the amount in the box, move the box up
  /// to it, unless the user is typing there right now.
  @override
  void didUpdateWidget(covariant VehicleBidCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = nextBidAfterUpdate(
      current: _bidAmount,
      newMinimum: widget.minimumNextBid,
      editing: _bidFocus.hasFocus,
    );
    if (next != _bidAmount) {
      _bidAmount = next;
      _bidController.text = _fmt(_bidAmount);
    }
  }

  @override
  void dispose() {
    _bidFocus.dispose();
    _bidController.dispose();
    super.dispose();
  }

  void _decreaseBid() {
    final min = widget.minimumNextBid;
    final next = _bidAmount - widget.bidIncrement;
    if (next >= min) {
      setState(() {
        _bidAmount = next;
        _bidController.text = _fmt(_bidAmount);
      });
    }
  }

  void _increaseBid() {
    setState(() {
      _bidAmount += widget.bidIncrement;
      _bidController.text = _fmt(_bidAmount);
    });
  }

  void _onBidTextChanged(String raw) {
    final cleaned = raw.replaceAll(',', '').replaceAll('₹', '').trim();
    final parsed = int.tryParse(cleaned);
    if (parsed != null) {
      _bidAmount = parsed;
    }
  }

  @override
  Widget build(BuildContext context) {
    final v = widget;
    final bool hasBid = v.yourBid > 0;
    final bool isWinning = hasBid && v.isWinning;
    final bool isLosing = hasBid && !v.isWinning;
    final bool isUpcoming = widget.isUpcoming;

    final cardBorderColor = isUpcoming
        ? AppColors.grey300
        : isWinning
        ? BidStatusStyle.win
        : isLosing
        ? BidStatusStyle.lose
        : AppColors.grey200;

    return Container(
      decoration: BoxDecoration(
        // Whole card tinted green while winning, red while losing.
        color: isUpcoming
            ? Colors.white
            : BidStatusStyle.cardBackground(
                isWinning: isWinning,
                isLosing: isLosing,
              ),
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: cardBorderColor, width: hasBid ? 1.5 : 1.0),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 8,
            spreadRadius: 0,
            offset: const Offset(0, 2),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 4,
            spreadRadius: 0,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ─────────────────────────────────────────────────
              // ROW 1: Image | Make · Reg · See More
              // ─────────────────────────────────────────────────
              // The text sets the row height (never under 108); the photo fills
              // the whole left side, so no empty space shows under it.
              Stack(
                children: [
                  // Image panel
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    width: 135.w,
                    child: Stack(
                      fit: StackFit.expand,
                      clipBehavior: Clip.none,
                      children: [
                        NetworkImageCarousel(
                          imageUrls: v.images,
                          height: double.infinity,
                        ),
                        // Timer badge — top-left, arrow notch points right
                        Positioned(
                          top: 4.h,
                          left: 0,
                          child: ExcludeSemantics(
                            child: TimerBadge(endAt: v.endAt, mirrored: true),
                          ),
                        ),
                        // Share — bottom right of the image
                        if (v.onShare != null)
                          Positioned(
                            bottom: 6.r,
                            right: 6.r,
                            child: ShareCircleButton(
                              size: 30.r,
                              onShare: v.onShare!,
                            ),
                          ),
                      ],
                    ),
                  ),

                  // Right panel
                  ConstrainedBox(
                    constraints: BoxConstraints(minHeight: 108.h),
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(145.w, 8.h, 10.w, 8.h),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          // Make + Model
                          GestureDetector(
                            onTap: v.onOpen,
                            child: Text(
                              v.title,
                              style: TextStyle(
                                fontFamily: 'Montserrat',
                                fontSize: 13.sp,
                                fontWeight: FontWeight.w600,
                                color: AppColors.black,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          SizedBox(height: 2.h),
                          // Reg · Year
                          Text(
                            v.subtitle,
                            style: TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: 11.sp,
                              color: AppColors.grey600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          // Bank / NBFC selling the vehicle
                          if (v.sellerName.isNotEmpty) ...[
                            SizedBox(height: 2.h),
                            Row(
                              children: [
                                Icon(
                                  v.sellerIcon,
                                  size: 11.sp,
                                  color: AppColors.primary,
                                ),
                                SizedBox(width: 4.w),
                                Expanded(
                                  child: Text(
                                    v.sellerName,
                                    style: TextStyle(
                                      fontFamily: 'Montserrat',
                                      fontSize: 11.sp,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.primary,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ],

                          // See More / Less pill
                          GestureDetector(
                            onTap: () => setState(() => _expanded = !_expanded),
                            child: Container(
                              constraints: BoxConstraints(minHeight: 26.h),
                              padding: EdgeInsets.symmetric(horizontal: 10.w),
                              margin: EdgeInsets.only(left: 30.w, top: 10.h),
                              decoration: BoxDecoration(
                                border: Border.all(
                                  width: 1.0,
                                  color: AppColors.grey400,
                                ),
                                borderRadius: BorderRadius.circular(13.r),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      _expanded
                                          ? context.l10n.aucSeeLess
                                          : context.l10n.seeMore,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'Montserrat',
                                        fontSize: 11.sp,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.black,
                                      ),
                                    ),
                                  ),
                                  SizedBox(width: 3.w),
                                  Icon(
                                    _expanded
                                        ? Icons.keyboard_arrow_up_rounded
                                        : Icons.keyboard_arrow_down_rounded,
                                    size: 16.r,
                                    color: AppColors.black,
                                  ),
                                ],
                              ),
                            ),
                          ),

                          SizedBox(height: 12.h),

                          // Remarks row — always visible: a highlighted
                          // winning / losing pill once the user has bid.
                          if (hasBid && !isUpcoming)
                            Center(
                              child: BidStatusPill(
                                isWinning: isWinning,
                                label: isWinning
                                    ? context.l10n.aucYouAreWinning
                                    : context.l10n.aucYouAreLosing,
                              ),
                            )
                          else
                            Center(
                              child: RichText(
                                text: TextSpan(
                                  style: TextStyle(
                                    fontFamily: 'Montserrat',
                                    fontSize: 8.sp,
                                    color: AppColors.grey700,
                                  ),
                                  children: [
                                    if (hasBid)
                                      TextSpan(
                                        text: isWinning
                                            ? context.l10n.aucYouAreWinning
                                            : context.l10n.aucYouAreLosing,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          color: isWinning
                                              ? const Color(0xFF2E7D32)
                                              : const Color(0xFFC62828),
                                        ),
                                      )
                                    else
                                      TextSpan(
                                        text: context.l10n
                                            .aucStartBiddingStartPrice(
                                              _fmt(v.minimumPrice),
                                            ),
                                        style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.secondary,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),

              // ─────────────────────────────────────────────────
              // EXPANDED DETAILS
              // ─────────────────────────────────────────────────
              if (_expanded)
                Padding(
                  padding: EdgeInsets.fromLTRB(12.w, 4.h, 12.w, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final (label1, value1, label2, value2) in v.details)
                        _OptGridRow(label1, value1, label2, value2),
                      if (v.remarks.isNotEmpty)
                        Padding(
                          padding: EdgeInsets.only(bottom: 6.h),
                          child: _Cell(
                            label: context.l10n.remarks,
                            value: v.remarks,
                          ),
                        ),
                      SizedBox(height: 4.h),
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
                      SizedBox(height: 8.h),
                      Row(
                        children: [
                          Expanded(
                            child: _BidChip(
                              label: context.l10n.your_bid,
                              value: v.yourBid > 0
                                  ? '₹ ${_fmt(v.yourBid)}'
                                  : '₹ 0',
                            ),
                          ),
                          SizedBox(width: 8.w),
                          Expanded(
                            child: _BidChip(
                              label: context.l10n.bids_left,
                              value: v.bidsLeft.toString(),
                            ),
                          ),
                          SizedBox(width: 8.w),
                          Expanded(
                            child: _BidChip(
                              label:
                                  v.bidsReceivedLabel ?? context.l10n.aucBids,
                              value: v.bidsReceived.toString(),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 8.h),
                      if (v.detailsFooter != null)
                        Align(
                          alignment: Alignment.centerRight,
                          child: v.detailsFooter,
                        ),
                      SizedBox(height: 6.h),
                    ],
                  ),
                ),

              // Start Price + Highest Bid — shown only when expanded
              if (_expanded)
                Padding(
                  padding: EdgeInsets.fromLTRB(10.w, 4.h, 10.w, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: _BidChip(
                          label: context.l10n.start_price,
                          value: '₹ ${_fmt(v.minimumPrice)}',
                        ),
                      ),
                      SizedBox(width: 8.w),
                      Expanded(
                        child: _BidChip(
                          label: context.l10n.aucHighestBid,
                          value: (v.currentHighestBid ?? 0) > 0
                              ? '₹ ${_fmt(v.currentHighestBid!)}'
                              : context.l10n.aucNoBids,
                        ),
                      ),
                    ],
                  ),
                ),

              // ─────────────────────────────────────────────────
              // BID ROW + REMARKS — hidden for upcoming auctions
              // ─────────────────────────────────────────────────
              if (isUpcoming)
                _InfoBar(
                  icon: Icons.schedule_rounded,
                  text: context.l10n.aucUpcomingBiddingNotStarted,
                )
              else if (v.closedLabel != null)
                _InfoBar(icon: Icons.lock_clock_rounded, text: v.closedLabel!)
              else ...[
                // BID ROW: ⊖  ₹ amount  ⊕   |   PLACE BID
                Padding(
                  padding: EdgeInsets.fromLTRB(10.w, 6.h, 10.w, 4.h),
                  child: Row(
                    children: [
                      // Amount box gets 3/5 of the row so long amounts fit.
                      Expanded(
                        flex: 3,
                        child: Container(
                          height: 30.h,
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: AppColors.grey300,
                              width: 1.0,
                            ),
                            borderRadius: BorderRadius.circular(19.r),
                          ),
                          child: Row(
                            children: [
                              GestureDetector(
                                onTap: _decreaseBid,
                                behavior: HitTestBehavior.opaque,
                                child: Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 8.w,
                                  ),
                                  child: Icon(
                                    Icons.remove_circle_outline_rounded,
                                    size: 20.r,
                                    color: AppColors.grey700,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: TextField(
                                  controller: _bidController,
                                  focusNode: _bidFocus,
                                  keyboardType: TextInputType.number,
                                  textAlign: TextAlign.center,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                  onChanged: _onBidTextChanged,
                                  style: TextStyle(
                                    fontFamily: 'Montserrat',
                                    fontSize: 13.sp,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.black,
                                  ),
                                  decoration: InputDecoration(
                                    prefixText: '₹ ',
                                    prefixStyle: TextStyle(
                                      fontFamily: 'Montserrat',
                                      fontSize: 13.sp,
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
                                onTap: _increaseBid,
                                behavior: HitTestBehavior.opaque,
                                child: Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 8.w,
                                  ),
                                  child: Icon(
                                    Icons.add_circle_outline_rounded,
                                    size: 20.r,
                                    color: AppColors.grey700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      SizedBox(width: 8.w),
                      Flexible(
                        flex: 2,
                        child: TourAnchor(
                          id: 'aucListBid',
                          child: GestureDetector(
                            onTap: _isPlacingBid ? null : _placeBid,
                            child: Container(
                              constraints: BoxConstraints(minHeight: 28.h),
                              padding: EdgeInsets.symmetric(horizontal: 10.w),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: _isPlacingBid
                                      ? [
                                          const Color(0xFFAA5555),
                                          const Color(0xFF884444),
                                        ]
                                      : [
                                          AppColors.ctaGradientStart,
                                          AppColors.ctaGradientEnd,
                                        ],
                                ),
                                borderRadius: BorderRadius.circular(19.r),
                              ),
                              alignment: Alignment.center,
                              child: _isPlacingBid
                                  ? SizedBox(
                                      width: 18.r,
                                      height: 18.r,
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
                                          fontSize: 12.sp,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.white,
                                          letterSpacing: 0.8,
                                        ),
                                      ),
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ], // end else (upcoming guard)

              if (v.footer != null) v.footer!,
            ],
          ),
          // Heart / share / watch — one evenly spaced column at the top right of the card.
          // Size and gaps use the same unit (.r) so the spacing stays equal on every screen.
          Positioned(
            top: 8.r,
            right: 8.r,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TourAnchor(
                  id: 'aucListWishlist',
                  child: WishlistButton(
                    isWishlisted: v.isWishlisted,
                    onTap: () => v.onWishlist(),
                    size: 30.r,
                  ),
                ),
                SizedBox(height: 6.r),
                WatchlistButton(
                  isWatchlisted: v.isWatchlisted,
                  onTap: () => v.onWatchlist(),
                  size: 30.r,
                  tooltip: context.l10n.aucWatchlist,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _placeBid() async {
    setState(() => _isPlacingBid = true);
    await widget.onPlaceBid(_bidAmount);
    if (mounted) setState(() => _isPlacingBid = false);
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

/// Grey bar shown instead of the bid box.
class _InfoBar extends StatelessWidget {
  final IconData icon;
  final String text;
  const _InfoBar({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(10.w, 6.h, 10.w, 10.h),
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.symmetric(vertical: 8.h),
        decoration: BoxDecoration(
          color: AppColors.grey100,
          borderRadius: BorderRadius.circular(8.r),
          border: Border.all(color: AppColors.grey300),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 14.r, color: AppColors.grey600),
            SizedBox(width: 6.w),
            Flexible(
              child: Text(
                text,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Montserrat',
                  fontSize: 11.sp,
                  fontWeight: FontWeight.w600,
                  color: AppColors.grey600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Like _GridRow but skips itself if both values are blank/dash/zero
class _OptGridRow extends StatelessWidget {
  final String label1;
  final String value1;
  final String label2;
  final String value2;
  const _OptGridRow(this.label1, this.value1, this.label2, this.value2);

  static bool _isEmpty(String v) {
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
    final v1empty = _isEmpty(value1);
    final v2empty = label2.isEmpty || _isEmpty(value2);
    // Skip entire row if both sides are empty
    if (v1empty && v2empty) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.only(bottom: 6.h),
      child: Row(
        children: [
          if (!v1empty)
            Expanded(
              child: _Cell(label: label1, value: value1),
            )
          else
            const Expanded(child: SizedBox()),
          SizedBox(width: 8.w),
          if (!v2empty && label2.isNotEmpty)
            Expanded(
              child: _Cell(label: label2, value: value2),
            )
          else
            const Expanded(child: SizedBox()),
        ],
      ),
    );
  }
}

class _Cell extends StatelessWidget {
  final String label;
  final String value;
  const _Cell({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontFamily: 'Montserrat',
            fontSize: 12.sp,
            color: AppColors.black,
            fontWeight: FontWeight.w400,
          ),
        ),

        Text(
          value.isNotEmpty ? value : '—',
          style: TextStyle(
            fontFamily: 'Montserrat',
            fontSize: 12.sp,
            fontWeight: FontWeight.w600,
            color: AppColors.black,
          ),
          maxLines: 6,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}

class _BidChip extends StatelessWidget {
  final String label;
  final String value;

  const _BidChip({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(minHeight: 36.h),
      decoration: BoxDecoration(
        color: AppColors.grey200,
        border: Border.all(color: AppColors.grey300),
        borderRadius: BorderRadius.circular(10.r),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Montserrat',
              fontSize: 10.sp,
              color: AppColors.grey500,
            ),
          ),

          Text(
            value,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Montserrat',
              fontSize: 12.sp,
              fontWeight: FontWeight.w600,
              color: AppColors.black,
            ),
          ),
        ],
      ),
    );
  }
}

/// Bid box value after new figures arrive: raised to [newMinimum] when it fell
/// below it (someone outbid), otherwise left as the user set it. Untouched while
/// the user is typing in it.
@visibleForTesting
int nextBidAfterUpdate({
  required int current,
  required int newMinimum,
  required bool editing,
}) {
  if (editing) return current;
  return current < newMinimum ? newMinimum : current;
}

/// Loading skeleton: mirrors [VehicleBidCard] and the list padding.
class VehicleBidCardSkeletonList extends StatelessWidget {
  final bool isUpcoming;
  const VehicleBidCardSkeletonList({super.key, this.isUpcoming = false});

  @override
  Widget build(BuildContext context) {
    return SkeletonList(
      count: 5,
      spacing: AppSpacing.s,
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.s,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      itemBuilder: (_, __) => _CardSkeleton(isUpcoming: isUpcoming),
    );
  }
}

class _CardSkeleton extends StatelessWidget {
  final bool isUpcoming;
  const _CardSkeleton({this.isUpcoming = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(
          color: isUpcoming ? AppColors.grey300 : AppColors.grey200,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: AppShimmer(
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SkeletonBox(width: 135.w, height: 108.h, radius: 0),
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(10.w, 8.h, 50.w, 8.h),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SkeletonBox(width: 110.w, height: 14.h),
                            SizedBox(height: 4.h),
                            SkeletonBox(width: 90.w, height: 11.h),
                            Padding(
                              padding: EdgeInsets.only(left: 30.w, top: 10.h),
                              child: SkeletonBox(
                                width: 84.w,
                                height: 26.h,
                                radius: 13,
                              ),
                            ),
                            SizedBox(height: 12.h),
                            SkeletonBox(width: 120.w, height: 9.h),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                if (isUpcoming)
                  Padding(
                    padding: EdgeInsets.fromLTRB(10.w, 6.h, 10.w, 10.h),
                    child: SkeletonBox(height: 32.h, radius: 8),
                  )
                else
                  Padding(
                    padding: EdgeInsets.fromLTRB(10.w, 6.h, 10.w, 4.h),
                    child: Row(
                      children: [
                        Expanded(child: SkeletonBox(height: 30.h, radius: 19)),
                        SizedBox(width: 8.w),
                        SkeletonBox(width: 110.w, height: 30.h, radius: 19),
                      ],
                    ),
                  ),
              ],
            ),
            Positioned(
              top: 8.h,
              right: 8.w,
              child: SkeletonBox.circle(size: 32.r),
            ),
            Positioned(
              top: 8.h + 32.r + 8.h,
              right: 8.w,
              child: SkeletonBox.circle(size: 32.r),
            ),
          ],
        ),
      ),
    );
  }
}
