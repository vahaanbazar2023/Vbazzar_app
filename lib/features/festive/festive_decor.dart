import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import 'festive_service.dart';
import 'festive_models.dart';

/// How strongly a screen is decorated.
enum FestiveLook {
  /// The screen's own colours, with decorations at the edges.
  day,

  /// A full night scene, for screens whose content sits on cards.
  night,

  /// [night], but the scene along the bottom goes away when the page scrolls.
  nightScroll,
}

/// Dresses a screen for the live festival without moving anything on it: colour behind the status bar,
/// branches, balloons or garlands in the top corners, and a scene along the bottom, all behind [child].
/// Nothing is live: just [child].
class FestiveBackdrop extends StatefulWidget {
  final Widget child;

  /// The screen's own background, still used under the decorations.
  final Color color;
  final FestiveLook look;
  const FestiveBackdrop({
    super.key,
    required this.child,
    this.color = Colors.white,
    this.look = FestiveLook.day,
  });

  /// True for a widget that sits on a decorated screen, so it can drop its own background.
  static bool isLive(BuildContext context) =>
      FestiveService.to.theme.value != null &&
      context.findAncestorWidgetOfExactType<FestiveBackdrop>() != null;

  /// True on a screen that is showing the night look: text straight on it must be light.
  static bool isNight(BuildContext context) {
    final look = context.findAncestorWidgetOfExactType<FestiveBackdrop>()?.look;
    final theme = FestiveService.to.theme.value;
    return look != null && _nightScene(theme, look) != null;
  }

  /// The night picture for a screen with this [look], or null when it stays a day screen.
  static String? _nightScene(FestiveTheme? theme, FestiveLook look) =>
      switch (look) {
        FestiveLook.day => null,
        FestiveLook.night => theme?.art('night'),
        FestiveLook.nightScroll =>
          theme?.art('night_title') ?? theme?.art('night'),
      };

  @override
  State<FestiveBackdrop> createState() => _FestiveBackdropState();
}

class _FestiveBackdropState extends State<FestiveBackdrop> {
  /// The page scrolls, so text passes over the bottom scene: [FestiveLook.nightScroll] hides it to stay readable.
  bool _scrolls = false;

  bool _onMetrics(ScrollMetricsNotification n) {
    final m = n.metrics;
    final page =
        m.axis == Axis.vertical &&
        m.viewportDimension > MediaQuery.sizeOf(context).height * 0.4;
    final scrolls = m.maxScrollExtent > 0;
    if (page && mounted && scrolls != _scrolls) {
      setState(() => _scrolls = scrolls);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.viewPaddingOf(context).top;
    return Obx(() {
      final theme = FestiveService.to.theme.value;
      final night = FestiveBackdrop._nightScene(theme, widget.look);
      // The same Stack either way, so a theme arriving late never rebuilds the screen from scratch.
      return Stack(
        fit: StackFit.expand,
        children: [
          if (theme != null)
            IgnorePointer(
              child: ExcludeSemantics(
                // White status-bar icons over the festival colour.
                child: AnnotatedRegion<SystemUiOverlayStyle>(
                  value: SystemUiOverlayStyle.light,
                  child: night != null
                      ? _night(theme, night)
                      : ColoredBox(
                          color: widget.color,
                          child: Stack(
                            children: [
                              Positioned(
                                top: 0,
                                left: 0,
                                right: 0,
                                height: top + 56,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        Color.lerp(
                                          theme.primary,
                                          Colors.black,
                                          0.35,
                                        )!,
                                        theme.primary.withValues(alpha: 0.8),
                                        theme.primary.withValues(alpha: 0),
                                      ],
                                      stops: [0, 0.75 * top / (top + 56), 1],
                                    ),
                                  ),
                                ),
                              ),
                              if (theme.art('left') case final left?)
                                Positioned(
                                  top: 0,
                                  left: 0,
                                  height: top * 0.95,
                                  child: Image.asset(
                                    left,
                                    fit: BoxFit.fitHeight,
                                  ),
                                ),
                              if (theme.art('right') case final right?)
                                Positioned(
                                  top: 0,
                                  right: 0,
                                  height: top + 40,
                                  child: Image.asset(
                                    right,
                                    fit: BoxFit.fitHeight,
                                  ),
                                ),
                              if (theme.art('bottom') case final bottom?)
                                Positioned(
                                  left: 0,
                                  right: 0,
                                  bottom: 0,
                                  child: Image.asset(
                                    bottom,
                                    fit: BoxFit.fitWidth,
                                  ),
                                ),
                            ],
                          ),
                        ),
                ),
              ),
            ),
          NotificationListener<ScrollMetricsNotification>(
            key: const ValueKey('screen'),
            onNotification: _onMetrics,
            child: widget.child,
          ),
        ],
      );
    });
  }

  /// One picture in two parts, so it fits any phone: the sky hangs from the top, the scene stands on the bottom.
  Widget _night(FestiveTheme theme, String scene) => ColoredBox(
    color: theme.nightColor,
    child: Stack(
      children: [
        if (theme.art('sky') case final sky?)
          Positioned(
            top: -12, // the branches end above the screen's title
            left: 0,
            right: 0,
            child: Image.asset(sky, fit: BoxFit.fitWidth),
          ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: AnimatedOpacity(
            opacity: _scrolls && widget.look == FestiveLook.nightScroll ? 0 : 1,
            duration: const Duration(milliseconds: 300),
            child: Image.asset(scene, fit: BoxFit.fitWidth),
          ),
        ),
      ],
    ),
  );
}

/// Puts the festival's hat on a round picture of [size]. No hat for this festival: just [child].
class FestiveHat extends StatelessWidget {
  final double size;
  final Widget child;
  const FestiveHat({super.key, required this.size, required this.child});

  @override
  Widget build(BuildContext context) => Obx(() {
    final theme = FestiveService.to.theme.value;
    final hat = theme?.art('hat');
    final fit = theme?.hatFit;
    final width = size * 0.7 * (fit?.size ?? 1);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        if (hat != null && fit != null)
          Positioned(
            top: size * 0.12 - width * fit.y,
            left: size * 0.506 - width * fit.x,
            width: width,
            child: IgnorePointer(
              child: ExcludeSemantics(child: Image.asset(hat)),
            ),
          ),
      ],
    );
  });
}
