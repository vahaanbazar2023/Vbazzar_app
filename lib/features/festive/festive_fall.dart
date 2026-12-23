import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// Snow (or confetti) falling over [child] for as long as [effect] is set.
///
/// It plays along with the finger: flakes blow away from a touch, follow a swipe or scroll, and a tap throws a
/// small flurry. Touches are only watched, never taken, so everything underneath works as usual.
/// Off when the phone asks for less motion.
class FestiveFall extends StatefulWidget {
  /// `snow` or `confetti`; null for none.
  final String? effect;
  final Widget child;
  const FestiveFall({super.key, required this.effect, required this.child});

  @override
  State<FestiveFall> createState() => _FestiveFallState();
}

class _Flake {
  double x, y, vx = 0, vy = 0;
  final double r, speed, phase;
  final int look;

  /// Seconds left, for flakes thrown by a tap. Null for the ones that keep falling.
  double? life;
  _Flake(
    this.x,
    this.y,
    this.r,
    this.speed,
    this.phase,
    this.look, [
    this.life,
  ]);
}

class _FestiveFallState extends State<FestiveFall>
    with SingleTickerProviderStateMixin {
  static const _colors = {
    'snow': [Color(0xFFA9DDF7), Color(0xFFFFFFFF), Color(0xFFC9E9F8)],
    'confetti': [
      Color(0xFFF6B830),
      Color(0xFFE22030),
      Color(0xFFFFD66E),
      Color(0xFFBE1022),
    ],
  };
  static const _reach = 90.0; // how far around the finger flakes are pushed

  final _rnd = Random();
  final _flakes = <_Flake>[];
  final _frame = ValueNotifier(0);
  late final Ticker _ticker = createTicker(_tick);
  Duration _last = Duration.zero;
  Size _size = Size.zero;
  Offset? _finger;
  double _time = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(FestiveFall old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    final on =
        _colors.containsKey(widget.effect) &&
        !MediaQuery.of(context).disableAnimations;
    if (on && !_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    } else if (!on && _ticker.isActive) {
      _ticker.stop();
      _flakes.clear();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  _Flake _new(double x, double y, [double? life]) {
    final near = _rnd.nextDouble(); // nearer flakes are bigger and faster
    return _Flake(
      x,
      y,
      2.2 + near * 4.2,
      34 + near * 46,
      _rnd.nextDouble() * 2 * pi,
      _rnd.nextInt(12),
      life,
    );
  }

  void _tick(Duration now) {
    final dt = min((now - _last).inMicroseconds / 1e6, 0.05);
    _last = now;
    if (_size.isEmpty) return;
    _time += dt;
    final wind = sin(_time * 0.35) * 10;
    while (_flakes.where((f) => f.life == null).length < 38) {
      _flakes.add(
        _new(_rnd.nextDouble() * _size.width, _rnd.nextDouble() * _size.height),
      );
    }
    for (final f in _flakes) {
      final finger = _finger;
      if (finger != null) {
        final away = Offset(f.x, f.y) - finger;
        final d = away.distance;
        if (d < _reach && d > 0.1) {
          final push = (1 - d / _reach) * 1500 * dt;
          f.vx += away.dx / d * push;
          f.vy += away.dy / d * push;
        }
      }
      final slow = exp(-2.2 * dt); // pushes die down and the flake floats again
      f.vx *= slow;
      f.vy *= slow;
      f.x += (f.vx + wind + sin(_time * 1.3 + f.phase) * 12) * dt;
      f.y += (f.vy + f.speed) * dt;
      if (f.life != null) {
        f.life = f.life! - dt;
      } else if (f.y > _size.height + 12 || f.y < -60) {
        f
          ..x = _rnd.nextDouble() * _size.width
          ..y = -10
          ..vx = 0
          ..vy = 0;
      } else if (f.x < -12) {
        f.x = _size.width + 10;
      } else if (f.x > _size.width + 12) {
        f.x = -10;
      }
    }
    _flakes.removeWhere((f) => (f.life ?? 1) <= 0);
    _frame.value++;
  }

  void _down(PointerDownEvent e) {
    _finger = e.localPosition;
    if (!_ticker.isActive || _flakes.length > 80) return;
    for (var i = 0; i < 12; i++) {
      final a = i * pi / 6 + _rnd.nextDouble() * 0.4;
      final v = 90 + _rnd.nextDouble() * 130;
      _flakes.add(
        _new(e.localPosition.dx, e.localPosition.dy, 1.4)
          ..vx = cos(a) * v
          ..vy = sin(a) * v - 60,
      );
    }
  }

  void _move(PointerMoveEvent e) {
    _finger = e.localPosition;
    for (final f in _flakes) {
      f.vx = (f.vx + e.localDelta.dx * 1.6).clamp(-420.0, 420.0);
      f.vy = (f.vy + e.localDelta.dy * 1.6).clamp(-420.0, 420.0);
    }
  }

  void _up(PointerEvent _) => _finger = null;

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: _down,
    onPointerMove: _move,
    onPointerUp: _up,
    onPointerCancel: _up,
    child: Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        IgnorePointer(
          child: RepaintBoundary(
            child: LayoutBuilder(
              builder: (_, box) {
                _size = box.biggest;
                return CustomPaint(
                  painter: _FallPainter(
                    _frame,
                    _flakes,
                    widget.effect,
                    _colors[widget.effect] ?? const [],
                  ),
                );
              },
            ),
          ),
        ),
      ],
    ),
  );
}

class _FallPainter extends CustomPainter {
  final ValueNotifier<int> frame;
  final List<_Flake> flakes;
  final String? effect;
  final List<Color> colors;
  _FallPainter(this.frame, this.flakes, this.effect, this.colors)
    : super(repaint: frame);

  @override
  void paint(Canvas canvas, Size size) {
    if (colors.isEmpty) return;
    final paint = Paint()..strokeCap = StrokeCap.round;
    for (final f in flakes) {
      final fade = min(1.0, (f.life ?? 1) * 1.6);
      paint.color = colors[f.look % colors.length].withValues(
        alpha: 0.85 * fade,
      );
      canvas.save();
      canvas.translate(f.x, f.y);
      canvas.rotate(f.phase + f.y * 0.012);
      if (effect == 'snow') {
        if (f.r > 4.4) {
          // The nearest ones are real six-armed snowflakes.
          final r = f.r * 1.5;
          paint
            ..color = const Color(0xFF8CCBEB).withValues(alpha: 0.9 * fade)
            ..strokeWidth = 1.2;
          for (var i = 0; i < 6; i++) {
            canvas.drawLine(Offset.zero, Offset(0, r), paint);
            canvas.drawLine(
              Offset(0, r * 0.55),
              Offset(r * 0.26, r * 0.82),
              paint,
            );
            canvas.drawLine(
              Offset(0, r * 0.55),
              Offset(-r * 0.26, r * 0.82),
              paint,
            );
            canvas.rotate(pi / 3);
          }
        } else {
          canvas.drawCircle(Offset.zero, f.r, paint);
        }
      } else {
        final rect = Rect.fromCenter(
          center: Offset.zero,
          // Gold leaf turns as it falls, so it glitters.
          width: f.r * (0.15 + 1.1 * cos(f.phase + f.y * 0.045).abs()),
          height: f.r * 1.5,
        );
        canvas.drawRect(rect, paint);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_FallPainter old) => old.effect != effect;
}
