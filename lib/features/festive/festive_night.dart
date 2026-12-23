import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'festive_decor.dart';
import 'festive_service.dart';

/// Pieces for the screens with the full "night" look: plans and rewards (see [FestiveLook]).

/// Rebuilds [builder] with true while this screen wears the night look.
class FestiveNight extends StatelessWidget {
  final Widget Function(BuildContext context, bool night) builder;
  const FestiveNight({super.key, required this.builder});

  @override
  Widget build(BuildContext context) =>
      Obx(() => builder(context, FestiveBackdrop.isNight(context)));
}

/// Cream used for cards on the night background.
const festiveCream = Color(0xFFFFF6EA);

/// A cream panel for text that normally sits straight on the white page. Not a night screen: just [child].
class FestiveNightPanel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  /// Centre the panel in the space there is, for empty and error states.
  final bool center;
  const FestiveNightPanel({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.center = false,
  });

  @override
  Widget build(BuildContext context) => FestiveNight(
    builder: (_, night) {
      if (!night) return child;
      final panel = Container(
        margin: center ? const EdgeInsets.all(20) : null,
        padding: padding,
        decoration: BoxDecoration(
          color: festiveCream,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE2B65B)),
        ),
        child: child,
      );
      return center ? Center(child: IntrinsicHeight(child: panel)) : panel;
    },
  );
}

/// Holly on a card's top-left corner and, with [hat], the festival's hat hung on the right one. The card keeps its
/// size and place. Not a night screen: just [child].
class FestiveDress extends StatelessWidget {
  final bool holly;
  final bool hat;
  final Widget child;
  const FestiveDress({
    super.key,
    this.holly = true,
    this.hat = false,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => FestiveNight(
    builder: (_, night) {
      final theme = FestiveService.to.theme.value;
      final leaf = night && holly ? theme?.art('holly') : null;
      final cap = night && hat ? theme?.art('cap') : null;
      return Stack(
        clipBehavior: Clip.none,
        children: [
          KeyedSubtree(key: const ValueKey('card'), child: child),
          if (leaf != null)
            Positioned(
              top: -12,
              left: -13,
              width: 40,
              child: IgnorePointer(
                child: ExcludeSemantics(child: Image.asset(leaf)),
              ),
            ),
          if (cap != null)
            Positioned(
              top: -20,
              right: -14,
              width: 56,
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: Transform.rotate(angle: 0.3, child: Image.asset(cap)),
                ),
              ),
            ),
        ],
      );
    },
  );
}

/// A shiny gold rim and glass shine round a red button. Not a night screen: just [child].
class FestiveGoldRim extends StatelessWidget {
  final Widget child;
  const FestiveGoldRim({super.key, required this.child});

  @override
  Widget build(BuildContext context) => FestiveNight(
    builder: (_, night) => !night
        ? child
        : CustomPaint(
            painter: const _Rim(),
            foregroundPainter: const _Shine(),
            child: Padding(
              padding: const EdgeInsets.all(_Rim.width),
              child: child,
            ),
          ),
  );
}

class _Rim extends CustomPainter {
  const _Rim();
  static const width = 5.0;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    final pill = RRect.fromRectAndRadius(box, Radius.circular(size.height / 2));
    canvas
      ..drawRRect(
        pill.shift(const Offset(0, 5)),
        Paint()
          ..color = const Color(0x80300000)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
      )
      ..drawRRect(
        pill,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFFFFE48A),
              Color(0xFFD9A11A),
              Color(0xFFFFF3B8),
              Color(0xFF9A6200),
              Color(0xFFE8B33A),
            ],
            stops: [0, .28, .46, .72, 1],
          ).createShader(box),
      )
      ..drawRRect(
        pill.deflate(width - 1.8),
        Paint()..color = const Color(0xFF5A2A00),
      );
  }

  @override
  bool shouldRepaint(_Rim old) => false;
}

class _Shine extends CustomPainter {
  const _Shine();

  @override
  void paint(Canvas canvas, Size size) {
    const inset = _Rim.width + 1.5;
    final box = Rect.fromLTRB(
      inset + 4,
      inset,
      size.width - inset - 4,
      size.height * .48,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(box, Radius.circular(box.height)),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x66FFFFFF), Color(0x0DFFFFFF)],
        ).createShader(box),
    );
  }

  @override
  bool shouldRepaint(_Shine old) => false;
}

/// The night scene as the last thing on a scrolling page, edge to edge past [margin] on both sides.
class FestiveNightFooter extends StatelessWidget {
  final String scene;
  final double margin;
  const FestiveNightFooter(this.scene, {super.key, required this.margin});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, box) {
      final width = box.maxWidth + margin * 2;
      return SizedBox(
        height: width * 0.8,
        child: OverflowBox(
          maxWidth: width,
          child: ExcludeSemantics(
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (r) => const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x00FFFFFF), Colors.white],
                stops: [0, 0.22],
              ).createShader(r),
              child: Image.asset(
                scene,
                width: width,
                fit: BoxFit.fitWidth,
                alignment: Alignment.bottomCenter,
              ),
            ),
          ),
        ),
      );
    },
  );
}
