import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../core/extensions/context_extensions.dart';
import 'festive_service.dart';

const _ink = Color(0xFF6B0000);

/// The live offer as a gift along the bottom of a plan card. What the plan earns is always readable; a tap picks the
/// plan, pops the gift open and counts the days up to the new total. Nothing at all when the plan earns no extra days or
/// coins.
class FestivePlanGift extends StatefulWidget {
  final String typeCode;
  final double price;

  /// The plan's own days, before the bonus. Null when it isn't known: then no total is shown.
  final int? days;

  /// An opened gift closes when another plan is picked.
  final bool isSelected;
  final VoidCallback onPick;

  const FestivePlanGift({
    super.key,
    required this.typeCode,
    required this.price,
    required this.days,
    required this.isSelected,
    required this.onPick,
  });

  @override
  State<FestivePlanGift> createState() => _FestivePlanGiftState();
}

class _FestivePlanGiftState extends State<FestivePlanGift>
    with TickerProviderStateMixin {
  /// Wiggles the closed gift now and then, so people see it can be tapped.
  late final _hint = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3200),
  );
  late final _burst = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );
  bool _open = false;
  bool _still = false; // the phone asks for less motion

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.of(context).disableAnimations;
    _syncHint();
  }

  @override
  void didUpdateWidget(FestivePlanGift old) {
    super.didUpdateWidget(old);
    if (_open && !widget.isSelected && old.isSelected) {
      _open = false;
      _syncHint();
    }
  }

  @override
  void dispose() {
    _hint.dispose();
    _burst.dispose();
    super.dispose();
  }

  void _syncHint() {
    if (_open || _still) {
      _hint
        ..stop()
        ..value = 0;
    } else if (!_hint.isAnimating) {
      _hint.repeat();
    }
  }

  void _tap() {
    widget.onPick();
    setState(() => _open = !_open);
    _syncHint();
    if (_open) {
      HapticFeedback.mediumImpact();
      if (!_still) _burst.forward(from: 0);
    }
  }

  @override
  Widget build(BuildContext context) => Obx(() {
    final offer = FestiveService.to.offer.value;
    final extra = offer?.daysFor(widget.typeCode, widget.price) ?? 0;
    final coins = offer?.coinsFor(widget.typeCode, widget.price) ?? 0;
    if (offer == null || extra <= 0 && coins <= 0) {
      return const SizedBox.shrink();
    }
    final l10n = context.l10n;
    final days = widget.days;
    final ends = offer.endsOn;
    final lang = Localizations.localeOf(context).languageCode;

    return Semantics(
      button: true,
      expanded: _open,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _tap,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              padding: EdgeInsets.fromLTRB(12.w, 4.h, 10.w, 4.h),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Color(0xFFF7C548),
                    Color(0xFFFFE79A),
                    Color(0xFFF2B632),
                  ],
                ),
              ),
              child: Row(
                children: [
                  _Gift(open: _open, still: _still, hint: _hint),
                  SizedBox(width: 10.w),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          extra > 0
                              ? l10n.festPlusDays('$extra')
                              : '+ ${l10n.festExtraCoins('$coins')}',
                          style: _style(14, FontWeight.w800),
                        ),
                        if (extra > 0 && coins > 0)
                          Text(
                            '+ ${l10n.festExtraCoins('$coins')}',
                            style: _style(10.5, FontWeight.w600),
                          ),
                        AnimatedSize(
                          duration: Duration(milliseconds: _still ? 1 : 260),
                          curve: Curves.easeOut,
                          alignment: Alignment.topLeft,
                          child: !_open
                              ? const SizedBox(width: double.infinity)
                              : Padding(
                                  padding: EdgeInsets.only(top: 3.h),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      if (days != null && extra > 0)
                                        TweenAnimationBuilder<int>(
                                          tween: IntTween(
                                            begin: days,
                                            end: days + extra,
                                          ),
                                          duration: Duration(
                                            milliseconds: _still ? 1 : 900,
                                          ),
                                          curve: Curves.easeOutCubic,
                                          builder: (_, n, _) => Text(
                                            '$days + $extra = '
                                            '${l10n.festTotalDays('$n')}',
                                            style: _style(13, FontWeight.w800),
                                          ),
                                        ),
                                      if (ends != null)
                                        Text(
                                          l10n.festOfferEnds(
                                            DateFormat(
                                              'd MMM yyyy',
                                              lang,
                                            ).format(ends),
                                          ),
                                          style: _style(10, FontWeight.w500),
                                        ),
                                    ],
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: 6.w),
                  if (_open)
                    Icon(
                      Icons.keyboard_arrow_up_rounded,
                      color: _ink,
                      size: 20.r,
                    )
                  else
                    Container(
                      constraints: BoxConstraints(maxWidth: 130.w),
                      padding: EdgeInsets.symmetric(
                        horizontal: 10.w,
                        vertical: 4.h,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFB3161B),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        l10n.festTapToOpen,
                        textAlign: TextAlign.center,
                        style: _style(
                          10.5,
                          FontWeight.w700,
                        ).copyWith(color: Colors.white),
                      ),
                    ),
                ],
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _BurstPainter(_burst, Offset(28.w, 18.h)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  });

  TextStyle _style(double size, FontWeight weight) => TextStyle(
    fontFamily: 'Montserrat',
    fontSize: size.sp,
    fontWeight: weight,
    height: 1.25,
    color: _ink,
  );
}

/// The gift box: wiggles while closed, and its lid flies up when it opens.
class _Gift extends StatelessWidget {
  final bool open;
  final bool still;
  final Animation<double> hint;
  const _Gift({required this.open, required this.still, required this.hint});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: AnimatedBuilder(
      animation: hint,
      builder: (_, box) {
        final t = (hint.value / 0.25).clamp(0.0, 1.0);
        return Transform.rotate(
          angle: math.sin(t * math.pi * 6) * (1 - t) * 0.2,
          alignment: Alignment.bottomCenter,
          child: box,
        );
      },
      child: SizedBox.square(
        dimension: 34.r,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: open ? 1 : 0),
          duration: Duration(milliseconds: still ? 1 : 420),
          curve: Curves.easeOutBack,
          builder: (_, v, _) => Stack(
            fit: StackFit.expand,
            clipBehavior: Clip.none,
            children: [
              Image.asset('assets/images/festive/gift_box.webp'),
              Transform.translate(
                offset: Offset(v * 7.r, v * -7.r),
                child: Transform.rotate(
                  angle: v * 0.42,
                  child: Image.asset('assets/images/festive/gift_lid.webp'),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Confetti and stars out of the gift, over the plan card.
class _BurstPainter extends CustomPainter {
  final Animation<double> play;
  final Offset from;
  _BurstPainter(this.play, this.from) : super(repaint: play);

  static const _colors = [
    Color(0xFFE02027),
    Color(0xFFFFB300),
    Color(0xFF1B8A4B),
    Color(0xFFFF7A59),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final t = play.value;
    if (t == 0 || t == 1) return;
    final rnd = math.Random(7); // the same pieces on every frame
    final paint = Paint();
    for (var i = 0; i < 34; i++) {
      final angle = -math.pi * (0.04 + 0.62 * rnd.nextDouble());
      final speed = 110 + rnd.nextDouble() * 230;
      final r = 2.5 + rnd.nextDouble() * 3;
      final spin = rnd.nextDouble() * 9;
      paint.color = _colors[i % 4].withValues(
        alpha: math.min(1, (1 - t) * 2.5),
      );
      canvas
        ..save()
        ..translate(
          from.dx + math.cos(angle) * speed * t,
          from.dy + math.sin(angle) * speed * t + 190 * t * t,
        )
        ..rotate(spin * (1 + t));
      if (i.isEven) {
        canvas.drawRect(
          Rect.fromCenter(center: Offset.zero, width: r * 1.3, height: r * 2.2),
          paint,
        );
      } else {
        final star = Path();
        for (var p = 0; p < 10; p++) {
          final d = p.isEven ? r * 1.6 : r * 0.7;
          final a = p * math.pi / 5;
          p == 0
              ? star.moveTo(d, 0)
              : star.lineTo(math.cos(a) * d, math.sin(a) * d);
        }
        canvas.drawPath(star..close(), paint);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) => old.from != from;
}
