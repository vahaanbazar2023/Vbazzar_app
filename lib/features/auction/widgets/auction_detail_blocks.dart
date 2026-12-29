import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/design_system/molecules/share_circle_button.dart';
import '../../../core/design_system/tokens/app_spacing.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../app_tour/screen_tour.dart';

// Building blocks of the vehicle page, shared by live and salvage auctions.

class DetailSectionCard extends StatelessWidget {
  final List<Widget> children;
  const DetailSectionCard({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: AppRadius.borderRadiusMd,
        border: Border.all(color: AppColors.grey200),
        boxShadow: [
          BoxShadow(
            color: const Color(0x0A000000),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(children: children),
    );
  }
}

class DetailInfoBox extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const DetailInfoBox({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(16.r, 12.r, 12.r, 16.r),
      decoration: BoxDecoration(
        color: AppColors.grey50,
        borderRadius: BorderRadius.circular(8.r),
        border: Border.all(color: AppColors.grey200),
      ),
      child: Column(
        children: [
          Icon(icon, size: 20.r, color: AppColors.grey600),
          SizedBox(height: 4.h),
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 10.sp,
              color: AppColors.grey500,
            ),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: 2.h),
          Text(
            value,
            style: TextStyle(
              fontFamily: 'Montserrat',
              fontSize: 12.sp,
              fontWeight: FontWeight.w600,
              color: AppColors.black,
            ),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class BidInfoRow extends StatelessWidget {
  final String label;
  final String value;
  final bool isLast;
  const BidInfoRow({
    super.key,
    required this.label,
    required this.value,
    this.isLast = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: 11.h,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  '$label :',
                  style: TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 13.sp,
                    color: AppColors.grey700,
                  ),
                ),
              ),
              SizedBox(width: 8.w),
              Text(
                value,
                style: TextStyle(
                  fontFamily: 'Montserrat',
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w600,
                  color: AppColors.black,
                ),
              ),
            ],
          ),
        ),
        if (!isLast)
          Divider(
            height: 1,
            thickness: 1,
            color: AppColors.grey100,
            indent: AppSpacing.md,
            endIndent: AppSpacing.md,
          ),
      ],
    );
  }
}

class DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final bool isLast;
  const DetailRow({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.isLast = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: 11.h,
          ),
          child: Row(
            children: [
              Icon(icon, size: 16.r, color: AppColors.grey500),
              SizedBox(width: 8.w),
              Expanded(
                flex: 2,
                child: Text(
                  label,
                  style: TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 12.sp,
                    color: AppColors.grey600,
                  ),
                ),
              ),
              Expanded(
                flex: 3,
                child: Text(
                  value,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w600,
                    color: AppColors.black,
                  ),
                  softWrap: true,
                ),
              ),
            ],
          ),
        ),
        if (!isLast)
          Divider(
            height: 1,
            thickness: 1,
            color: AppColors.grey100,
            indent: AppSpacing.md,
            endIndent: AppSpacing.md,
          ),
      ],
    );
  }
}

/// Card that opens on tap to show [children] (usually [DetailRow]s).
class DetailAccordion extends StatefulWidget {
  final String title;
  final IconData icon;
  final bool initiallyExpanded;
  final List<Widget> children;
  const DetailAccordion({
    super.key,
    required this.title,
    this.icon = Icons.directions_car_outlined,
    this.initiallyExpanded = false,
    required this.children,
  });

  @override
  State<DetailAccordion> createState() => _DetailAccordionState();
}

class _DetailAccordionState extends State<DetailAccordion> {
  late bool _expanded = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: AppRadius.borderRadiusMd,
        border: Border.all(color: AppColors.grey200),
        boxShadow: [
          BoxShadow(
            color: const Color(0x0A000000),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          // Header tap row
          InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: 14.h,
              ),
              color: _expanded
                  ? AppColors.lightOrange.withOpacity(0.18)
                  : AppColors.white,
              child: Row(
                children: [
                  Icon(widget.icon, size: 18.r, color: AppColors.primary),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: Text(
                      widget.title,
                      style: TextStyle(
                        fontFamily: 'Montserrat',
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w600,
                        color: AppColors.black,
                      ),
                    ),
                  ),
                  AnimatedRotation(
                    turns: _expanded ? 0.5 : 0,
                    duration: const Duration(milliseconds: 250),
                    child: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 22.r,
                      color: AppColors.grey600,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Expandable content
          AnimatedCrossFade(
            firstChild: const SizedBox.shrink(),
            secondChild: Column(
              children: [
                Divider(height: 1, thickness: 1, color: AppColors.grey100),
                ...widget.children,
              ],
            ),
            crossFadeState: _expanded
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            duration: const Duration(milliseconds: 280),
          ),
        ],
      ),
    );
  }
}

/// Title strip between rows of a [DetailAccordion].
class DetailSubHeader extends StatelessWidget {
  final IconData icon;
  final String title;
  const DetailSubHeader({super.key, required this.icon, required this.title});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 10.h),
      color: AppColors.grey50,
      child: Row(
        children: [
          Icon(icon, size: 16.r, color: AppColors.primary),
          SizedBox(width: 6.w),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 12.sp,
                fontWeight: FontWeight.w600,
                color: AppColors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// What happened to an amount entered in [BidAmountSheet]: [error] is shown under the box, [close] ends the sheet.
typedef BidSheetResult = ({String? error, bool close});

/// Bottom sheet asking for a bid amount.
class BidAmountSheet extends StatefulWidget {
  final String subtitle;
  final int minimumBid;
  final int bidsLeft;
  final int bidsReceived;
  final String? bidsReceivedLabel;

  /// Returns what is wrong with the amount, or null when it can be sent.
  final String? Function(int amount)? validate;
  final Future<BidSheetResult> Function(int amount) onSubmit;

  const BidAmountSheet({
    super.key,
    required this.subtitle,
    required this.minimumBid,
    required this.bidsLeft,
    required this.bidsReceived,
    this.bidsReceivedLabel,
    this.validate,
    required this.onSubmit,
  });

  @override
  State<BidAmountSheet> createState() => _BidAmountSheetState();
}

class _BidAmountSheetState extends State<BidAmountSheet> {
  final _amountCtrl = TextEditingController();
  bool _isSubmitting = false;
  String? _errorText;

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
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

  Future<void> _submit() async {
    final raw = _amountCtrl.text.replaceAll(',', '').trim();
    final amount = int.tryParse(raw);
    if (amount == null || amount <= 0) {
      setState(() => _errorText = context.l10n.enterValidBidAmount);
      return;
    }
    final problem = widget.validate?.call(amount);
    if (problem != null) {
      setState(() => _errorText = problem);
      return;
    }
    setState(() {
      _errorText = null;
      _isSubmitting = true;
    });

    final result = await widget.onSubmit(amount);

    if (!mounted) return;
    setState(() {
      _isSubmitting = false;
      _errorText = result.error;
    });
    if (result.close && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final keyboardH = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: keyboardH),
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Drag handle
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: AppColors.grey300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                // Title
                Text(
                  context.l10n.placeBid,
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 18.sp,
                    fontWeight: FontWeight.w600,
                    color: AppColors.black,
                  ),
                ),
                Text(
                  widget.subtitle,
                  style: TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 12.sp,
                    color: AppColors.grey500,
                  ),
                ),
                const SizedBox(height: 16),
                // Bid info strip
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.grey50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.grey200),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _BidInfoItem(
                          label: context.l10n.minBid,
                          value: '₹${_fmt(widget.minimumBid)}',
                        ),
                      ),
                      Container(width: 1, height: 32, color: AppColors.grey200),
                      Expanded(
                        child: _BidInfoItem(
                          label: context.l10n.bids_left,
                          value: widget.bidsLeft.toString().padLeft(2, '0'),
                        ),
                      ),
                      Container(width: 1, height: 32, color: AppColors.grey200),
                      Expanded(
                        child: _BidInfoItem(
                          label:
                              widget.bidsReceivedLabel ??
                              context.l10n.bids_received,
                          value: widget.bidsReceived.toString().padLeft(2, '0'),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                // Amount input
                Text(
                  context.l10n.yourBidAmount,
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 13.sp,
                    fontWeight: FontWeight.w600,
                    color: AppColors.grey700,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _amountCtrl,
                  keyboardType: TextInputType.number,
                  autofocus: true,
                  onChanged: (_) {
                    if (_errorText != null) setState(() => _errorText = null);
                  },
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 20.sp,
                    fontWeight: FontWeight.w600,
                    color: AppColors.black,
                  ),
                  decoration: InputDecoration(
                    hintText: '0',
                    prefixText: '₹ ',
                    prefixStyle: TextStyle(
                      fontFamily: 'Montserrat',
                      fontSize: 20.sp,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
                    ),
                    errorText: _errorText,
                    filled: true,
                    fillColor: AppColors.grey50,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: AppColors.grey300),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: AppColors.grey300),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(
                        color: AppColors.primary,
                        width: 2,
                      ),
                    ),
                    errorBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: AppColors.error),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                GradientButton.filled(
                  text: context.l10n.placeBid,
                  width: double.infinity,
                  isLoading: _isSubmitting,
                  onPressed: _isSubmitting ? null : _submit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BidInfoItem extends StatelessWidget {
  final String label;
  final String value;
  const _BidInfoItem({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'Plus Jakarta Sans',
            fontSize: 10.sp,
            color: AppColors.grey500,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontFamily: 'Montserrat',
            fontSize: 13.sp,
            fontWeight: FontWeight.w600,
            color: AppColors.black,
          ),
        ),
      ],
    );
  }
}

/// Photos with the countdown and share button, and the vehicle's name under them.
class DetailPhotoHeader extends StatelessWidget {
  final List<String> images;

  /// ISO end time for the countdown.
  final String endAt;
  final String title;
  final Future<void> Function()? onShare;
  const DetailPhotoHeader({
    super.key,
    required this.images,
    required this.endAt,
    required this.title,
    this.onShare,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── Image carousel ────────────────────────
        TourAnchor(
          id: 'aucDetailImages',
          child: ClipRRect(
            borderRadius: AppRadius.borderRadiusMd,
            child: Stack(
              children: [
                NetworkImageCarousel(imageUrls: images, height: 200.h),
                Positioned(
                  top: 0,
                  right: 0,
                  child: TourAnchor(
                    id: 'aucDetailTimer',
                    child: ExcludeSemantics(child: TimerBadge(endAt: endAt)),
                  ),
                ),
                // Share — bottom right of the image
                if (onShare != null)
                  Positioned(
                    bottom: 10,
                    right: 10,
                    child: ShareCircleButton(onShare: onShare!),
                  ),
              ],
            ),
          ),
        ),
        SizedBox(height: AppSpacing.sm),

        // ── Vehicle title ─────────────────────────
        Center(
          child: Text(
            title,
            style: TextStyle(
              fontFamily: 'Montserrat',
              fontSize: 15.sp,
              fontWeight: FontWeight.w600,
              color: AppColors.black,
            ),
          ),
        ),
        Center(
          child: Container(
            margin: EdgeInsets.only(top: 5.h, bottom: AppSpacing.sm),
            height: 3.h,
            width: 55.w,
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(2.r),
            ),
          ),
        ),
      ],
    );
  }
}

/// Fixed bar at the bottom: a price and the bid button.
class DetailBidBar extends StatelessWidget {
  final String label;
  final String amount;
  final String buttonText;
  final bool isLoading;
  final VoidCallback? onPressed;
  const DetailBidBar({
    super.key,
    required this.label,
    required this.amount,
    required this.buttonText,
    this.isLoading = false,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: AppColors.white,
        border: Border(top: BorderSide(color: AppColors.grey200)),
        boxShadow: [
          BoxShadow(
            color: const Color(0x14000000),
            blurRadius: 12,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 11.sp,
                    color: AppColors.grey600,
                  ),
                ),
                Text(
                  amount,
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 18.sp,
                    fontWeight: FontWeight.w600,
                    color: AppColors.black,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: AppSpacing.md),
          Expanded(
            child: TourAnchor(
              id: 'aucDetailBid',
              child: GradientButton.filled(
                text: buttonText,
                isLoading: isLoading,
                onPressed: onPressed,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
