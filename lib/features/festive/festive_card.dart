import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'festive_service.dart';

/// Dresses a card for the live festival: a light tint, a sprig in the corner and (for snow) a snow-covered top
/// edge. The card keeps its size, and everything in [child] stays where it is. Nothing live: just [child].
class FestiveCard extends StatelessWidget {
  final double radius;

  /// The card's own background is dark, or a photo: leave out the tint.
  final bool tint;

  /// Draw the decorations over [child] instead of behind it.
  final bool onTop;
  final Widget child;
  const FestiveCard({
    super.key,
    required this.radius,
    this.tint = true,
    this.onTop = false,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => Obx(() {
    final theme = FestiveService.to.theme.value;
    final sprig = theme?.art('sprig') ?? theme?.art('right');
    return Stack(
      fit: StackFit.expand,
      children: [
        if (onTop) KeyedSubtree(key: const ValueKey('card'), child: child),
        if (theme != null)
          IgnorePointer(
            child: ExcludeSemantics(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(radius),
                child: LayoutBuilder(
                  builder: (_, box) => Stack(
                    fit: StackFit.expand,
                    children: [
                      if (tint)
                        DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Color.lerp(theme.background, Colors.white, .1)!,
                                Colors.white,
                              ],
                            ),
                          ),
                        ),
                      if (sprig != null)
                        Positioned(
                          top: 0,
                          right: 0,
                          width: box.maxWidth * (onTop ? 0.36 : 0.46),
                          child: Image.asset(sprig),
                        ),
                      if (theme.effect == 'snow')
                        CustomPaint(
                          painter: FestiveSnowCap(light: tint || onTop),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        if (!onTop) KeyedSubtree(key: const ValueKey('card'), child: child),
      ],
    );
  });
}

/// Snow lying on the card's top edge, with a few drips.
class FestiveSnowCap extends CustomPainter {
  /// On a light card the snow needs a stronger blue edge to be seen.
  final bool light;
  final double maxHeight;
  const FestiveSnowCap({required this.light, this.maxHeight = 13});

  static const _drips = [.9, .45, .75, .35, 1.0, .5, .8, .4, .65];

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width / _drips.length;
    final h = (size.width * 0.075).clamp(6.0, maxHeight);
    final snow = Path()
      ..moveTo(-2, -2)
      ..lineTo(-2, h * 0.5);
    for (var i = 0; i < _drips.length; i++) {
      final x = i * w, low = h * _drips[i];
      snow.cubicTo(
        x + w * .15,
        low * 1.25,
        x + w * .85,
        low * 1.25,
        x + w,
        h * 0.35,
      );
    }
    snow
      ..lineTo(size.width + 2, -2)
      ..close();
    canvas.drawPath(
      snow.shift(const Offset(0, 1.2)),
      Paint()..color = Color(light ? 0xFFA8D3EA : 0x66000000),
    );
    canvas.drawPath(
      snow,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFCFE8F6), Colors.white],
        ).createShader(Rect.fromLTWH(0, 0, size.width, h)),
    );
  }

  @override
  bool shouldRepaint(FestiveSnowCap old) => old.light != light;
}

/// A service picture (Auction Zone, Buy & Sell…) whose character wears the festival's hat.
class FestiveServiceImage extends StatelessWidget {
  final String asset;

  /// Space kept free above the picture for the hat, only while there is one.
  final double hatRoom;
  const FestiveServiceImage(this.asset, {super.key, this.hatRoom = 0});

  /// Per picture: its width ÷ height, then where the hat's brim sits (centre x, y) and the hat's width, all as
  /// fractions of the picture's width.
  static const _heads = {
    'auction': (564 / 497, .48, .083, .315),
    'buy_sell': (405 / 500, .395, .125, .5),
    'fms': (576 / 504, .51, .104, .295),
    'insurance_finanace': (635 / 484, .675, .094, .25),
    'inspection': (651 / 412, .71, .069, .23),
    'spare_parts': (611 / 459, .775, .083, .23),
  };

  @override
  Widget build(BuildContext context) => Obx(() {
    final theme = FestiveService.to.theme.value;
    final hat = theme?.art('hat');
    final head = _heads[asset.split('/').last.split('.').first];
    final picture = Image.asset(asset, fit: BoxFit.contain);
    if (theme == null || hat == null || head == null) return picture;
    final fit = theme.hatFit;
    final (ratio, x, y, width) = head;
    return Padding(
      padding: EdgeInsets.only(top: hatRoom),
      child: Center(
        child: AspectRatio(
          aspectRatio: ratio,
          child: LayoutBuilder(
            builder: (_, box) {
              final w = box.maxWidth, hatW = width * w * fit.size;
              return Stack(
                clipBehavior: Clip.none,
                fit: StackFit.expand,
                children: [
                  picture,
                  Positioned(
                    left: x * w - hatW * fit.x,
                    top: y * w - hatW * fit.y,
                    width: hatW,
                    child: ExcludeSemantics(child: Image.asset(hat)),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  });
}
