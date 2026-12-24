import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/focuspath_colors.dart';

/// Encouraging celebration poses performed by FocusPath's chibi dragonfly mascot.
enum MascotGesture {
  wingFlutterBounce(
    id: 'wing_flutter_bounce',
    headline: 'Brilliant focus!',
    lines: [
      'Your wings are warmed up—another solid block in the books!',
      'Calm, steady focus beats rushing every single time.',
    ],
  ),
  doubleThumbsUp(
    id: 'double_thumbs_up',
    headline: 'Double thumbs up!',
    lines: [
      'You stayed with it from start to finish. Seriously awesome!',
      'That consistency is how big goals get built.',
    ],
  ),
  victorySpinSalute(
    id: 'victory_spin_salute',
    headline: 'Mission accomplished!',
    lines: [
      'Salute to your discipline—you showed up and delivered!',
      'Clean finish! Take a breath and enjoy the win.',
    ],
  ),
  determinedFlex(
    id: 'determined_flex',
    headline: 'Unstoppable momentum!',
    lines: [
      'Look at that focus muscle growing stronger every day!',
      'Small completed blocks turn into massive breakthroughs.',
    ],
  ),
  highFiveCheer(
    id: 'high_five_cheer',
    headline: 'High five!',
    lines: [
      'You earned every single XP from that session!',
      'Way to protect your attention and see it through.',
    ],
  );

  const MascotGesture({
    required this.id,
    required this.headline,
    required this.lines,
  });

  final String id;
  final String headline;
  final List<String> lines;

  String pickLine([math.Random? random]) {
    final rng = random ?? math.Random();
    return lines[rng.nextInt(lines.length)];
  }

  static MascotGesture pickRandom([math.Random? random]) {
    final rng = random ?? math.Random();
    return MascotGesture.values[rng.nextInt(MascotGesture.values.length)];
  }
}

/// Lightweight, 0-KB-asset cartoon **chibi dragonfly** mascot rendered with pure
/// Flutter vector `CustomPainter` matching FocusPath's emerald green, soft cream,
/// and warm gold palette.
///
/// Performance-optimized for low-end Android devices:
/// - Wrapped in `RepaintBoundary` so animation repaints stay isolated.
/// - Respects `MediaQuery.disableAnimationsOf(context)`.
/// - Automatically pauses when offscreen via `TickerMode` (`SingleTickerProviderStateMixin`).
/// - Disposes its `AnimationController` cleanly.
class FocusMascotWidget extends StatefulWidget {
  const FocusMascotWidget({
    super.key,
    this.size = 96,
    this.gesture = MascotGesture.wingFlutterBounce,
    this.animate = true,
  });

  final double size;
  final MascotGesture gesture;
  final bool animate;

  @override
  State<FocusMascotWidget> createState() => _FocusMascotWidgetState();
}

class _FocusMascotWidgetState extends State<FocusMascotWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimationState();
  }

  @override
  void didUpdateWidget(covariant FocusMascotWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animate != widget.animate) {
      _syncAnimationState();
    }
  }

  void _syncAnimationState() {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (!widget.animate || disableAnimations) {
      _controller.stop();
      _controller.value = 0.5;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    return RepaintBoundary(
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: (!widget.animate || disableAnimations)
            ? CustomPaint(
                painter: _ChibiDragonflyPainter(
                  phase: 0.5,
                  gesture: widget.gesture,
                ),
              )
            : AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  return CustomPaint(
                    painter: _ChibiDragonflyPainter(
                      phase: _controller.value,
                      gesture: widget.gesture,
                    ),
                  );
                },
              ),
      ),
    );
  }
}

class _ChibiDragonflyPainter extends CustomPainter {
  const _ChibiDragonflyPainter({
    required this.phase,
    required this.gesture,
  });

  final double phase;
  final MascotGesture gesture;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w * 0.5;
    final cy = h * 0.52;
    final s = math.min(w, h);

    final wave = math.sin(phase * 2 * math.pi);
    final fastFlutter = math.sin(phase * 6 * math.pi);

    // Subtle gesture-specific vertical bounce and playful tilt
    final bounceY = switch (gesture) {
      MascotGesture.wingFlutterBounce => -s * 0.045 * wave.abs(),
      MascotGesture.victorySpinSalute => -s * 0.03 * (wave + 1) * 0.5,
      MascotGesture.highFiveCheer => -s * 0.04 * wave.abs(),
      MascotGesture.determinedFlex => -s * 0.02 * wave.abs(),
      MascotGesture.doubleThumbsUp => -s * 0.03 * wave.abs(),
    };
    final tiltRad = switch (gesture) {
      MascotGesture.victorySpinSalute => 0.14 * wave,
      MascotGesture.highFiveCheer => 0.07 * wave,
      MascotGesture.wingFlutterBounce => 0.04 * wave,
      _ => 0.025 * wave,
    };

    canvas.save();
    canvas.translate(cx, cy + bounceY);
    canvas.rotate(tiltRad);

    // 1. Floating sparkles (especially lively on wing-flutter / victory gestures)
    _drawSparkles(canvas, s, phase);

    // 2. Translucent iridescent dragonfly wings (4 teardrop wings)
    _drawWings(canvas, s, fastFlutter);

    // 3. Cute striped chibi dragonfly tail curving softly below body
    _drawTail(canvas, s);

    // 4. Plump emerald body & soft cream belly
    final bodyRect = Rect.fromCenter(
      center: Offset(0, s * 0.14),
      width: s * 0.28,
      height: s * 0.25,
    );
    canvas.drawOval(
      bodyRect,
      Paint()..color = FocusPathColors.primaryGreen,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(0, s * 0.15),
        width: s * 0.17,
        height: s * 0.16,
      ),
      Paint()..color = FocusPathColors.creamBackground,
    );

    // 5. Gesture arms (double thumbs up, salute, mini-flex, high-five, cheer)
    _drawGestureArms(canvas, s, wave);

    // 6. Big cute chibi head
    final headCenter = Offset(0, -s * 0.08);
    final headRx = s * 0.24;
    final headRy = s * 0.21;

    // Cute bouncy antennae with warm gold bulb tips
    _drawAntennae(canvas, headCenter, s, wave);

    // Head base (fresh emerald green)
    canvas.drawOval(
      Rect.fromCenter(
        center: headCenter,
        width: headRx * 2,
        height: headRy * 2,
      ),
      Paint()..color = FocusPathColors.freshLeafGreen,
    );
    // Soft highlight crest on top of head
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(headCenter.dx - s * 0.04, headCenter.dy - s * 0.12),
        width: s * 0.16,
        height: s * 0.07,
      ),
      Paint()..color = const Color(0x55FFFFFF),
    );

    // 7. Big expressive chibi eyes + rosy cheeks + cheerful smile
    _drawFace(canvas, headCenter, s);

    canvas.restore();
  }

  void _drawWings(Canvas canvas, double s, double flutter) {
    final upperAngle = 0.22 + flutter * 0.14;
    final lowerAngle = 0.48 - flutter * 0.10;

    final upperFill = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0xD9E6FBF0),
          Color(0xB8BCEFD3),
          Color(0xA6FFF3C4),
        ],
      ).createShader(Rect.fromCircle(center: Offset.zero, radius: s * 0.45));

    final lowerFill = Paint()..color = const Color(0xB8D8F5E5);
    final wingStroke = Paint()
      ..color = const Color(0xAA58B368)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.0, s * 0.015);

    void drawPair(double angle, double len, double width, double yOff, Paint fill) {
      for (final dir in [-1.0, 1.0]) {
        canvas.save();
        canvas.translate(dir * s * 0.06, yOff);
        canvas.rotate(dir * -angle);
        final rect = Rect.fromCenter(
          center: Offset(dir * len * 0.52, 0),
          width: len,
          height: width,
        );
        canvas.drawOval(rect, fill);
        canvas.drawOval(rect, wingStroke);
        // Delicate central wing vein
        canvas.drawLine(
          Offset(dir * s * 0.04, 0),
          Offset(dir * len * 0.82, 0),
          Paint()
            ..color = const Color(0x66277B4B)
            ..strokeWidth = math.max(0.8, s * 0.01),
        );
        canvas.restore();
      }
    }

    drawPair(upperAngle, s * 0.40, s * 0.145, s * 0.02, upperFill);
    drawPair(lowerAngle, s * 0.31, s * 0.115, s * 0.10, lowerFill);
  }

  void _drawTail(Canvas canvas, double s) {
    final segPaint = Paint()..color = FocusPathColors.webDeepGreen;
    final goldStripe = Paint()..color = FocusPathColors.highlightAmber;

    final segs = [
      (Offset(0, s * 0.27), s * 0.055),
      (Offset(s * 0.02, s * 0.34), s * 0.044),
      (Offset(s * 0.06, s * 0.40), s * 0.032),
    ];
    for (var i = 0; i < segs.length; i++) {
      final (center, r) = segs[i];
      canvas.drawCircle(center, r, i == 1 ? goldStripe : segPaint);
    }
  }

  void _drawAntennae(Canvas canvas, Offset head, double s, double wave) {
    final stemPaint = Paint()
      ..color = FocusPathColors.deepForestGreen
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.4, s * 0.022)
      ..strokeCap = StrokeCap.round;
    final tipPaint = Paint()..color = FocusPathColors.highlightAmber;

    for (final dir in [-1.0, 1.0]) {
      final start = Offset(head.dx + dir * s * 0.09, head.dy - s * 0.17);
      final ctrl = Offset(
        head.dx + dir * s * 0.15,
        head.dy - s * (0.29 + 0.02 * wave),
      );
      final end = Offset(
        head.dx + dir * s * (0.21 + 0.015 * wave),
        head.dy - s * 0.31,
      );
      final path = Path()
        ..moveTo(start.dx, start.dy)
        ..quadraticBezierTo(ctrl.dx, ctrl.dy, end.dx, end.dy);
      canvas.drawPath(path, stemPaint);
      canvas.drawCircle(end, s * 0.032, tipPaint);
    }
  }

  void _drawFace(Canvas canvas, Offset head, double s) {
    final eyeY = head.dy + s * 0.01;
    final eyeOffsetX = s * 0.095;
    final eyeR = s * 0.058;

    // Warm rosy cheeks
    final cheekPaint = Paint()..color = const Color(0x88FF9E80);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(head.dx - s * 0.145, head.dy + s * 0.07),
        width: s * 0.075,
        height: s * 0.042,
      ),
      cheekPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(head.dx + s * 0.145, head.dy + s * 0.07),
        width: s * 0.075,
        height: s * 0.042,
      ),
      cheekPaint,
    );

    final darkEye = Paint()..color = const Color(0xFF16281D);
    final whiteHighlight = Paint()..color = Colors.white;
    final winkArc = Paint()
      ..color = const Color(0xFF16281D)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.8, s * 0.025)
      ..strokeCap = StrokeCap.round;

    final winkRight = gesture == MascotGesture.doubleThumbsUp ||
        gesture == MascotGesture.victorySpinSalute;

    for (final dir in [-1.0, 1.0]) {
      final ex = head.dx + dir * eyeOffsetX;
      if (winkRight && dir > 0) {
        final rect = Rect.fromCenter(
          center: Offset(ex, eyeY + s * 0.01),
          width: eyeR * 1.9,
          height: eyeR * 1.4,
        );
        canvas.drawArc(rect, math.pi * 1.12, math.pi * 0.76, false, winkArc);
      } else {
        canvas.drawCircle(Offset(ex, eyeY), eyeR, darkEye);
        canvas.drawCircle(
          Offset(ex - eyeR * 0.30, eyeY - eyeR * 0.30),
          eyeR * 0.36,
          whiteHighlight,
        );
        canvas.drawCircle(
          Offset(ex + eyeR * 0.28, eyeY + eyeR * 0.28),
          eyeR * 0.16,
          whiteHighlight,
        );
      }
    }

    // Happy smile
    final smilePaint = Paint()
      ..color = const Color(0xFF16281D)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.6, s * 0.022)
      ..strokeCap = StrokeCap.round;
    final smileRect = Rect.fromCenter(
      center: Offset(head.dx, head.dy + s * 0.075),
      width: s * 0.12,
      height: s * 0.075,
    );
    canvas.drawArc(smileRect, 0.18 * math.pi, 0.64 * math.pi, false, smilePaint);
  }

  void _drawGestureArms(Canvas canvas, double s, double wave) {
    final armPaint = Paint()
      ..color = FocusPathColors.deepForestGreen
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(2.0, s * 0.032)
      ..strokeCap = StrokeCap.round;
    final handPaint = Paint()..color = FocusPathColors.highlightAmber;

    switch (gesture) {
      case MascotGesture.doubleThumbsUp:
        for (final dir in [-1.0, 1.0]) {
          final shoulder = Offset(dir * s * 0.11, s * 0.13);
          final hand = Offset(dir * s * 0.23, s * (0.06 - 0.02 * wave));
          canvas.drawLine(shoulder, hand, armPaint);
          canvas.drawCircle(hand, s * 0.036, handPaint);
          // Tiny upright thumb
          canvas.drawLine(
            hand,
            Offset(hand.dx, hand.dy - s * 0.055),
            Paint()
              ..color = FocusPathColors.highlightAmber
              ..strokeWidth = math.max(2.0, s * 0.028)
              ..strokeCap = StrokeCap.round,
          );
        }
        break;

      case MascotGesture.victorySpinSalute:
        // Left arm relaxed, right arm saluting near brow
        canvas.drawLine(
          Offset(-s * 0.11, s * 0.14),
          Offset(-s * 0.19, s * 0.20),
          armPaint,
        );
        final saluteElbow = Offset(s * 0.21, s * 0.07);
        final saluteHand = Offset(s * 0.16, -s * 0.14);
        canvas.drawLine(Offset(s * 0.11, s * 0.12), saluteElbow, armPaint);
        canvas.drawLine(saluteElbow, saluteHand, armPaint);
        canvas.drawCircle(saluteHand, s * 0.032, handPaint);
        break;

      case MascotGesture.determinedFlex:
        // Both tiny arms flexed upward like a mini power pose
        for (final dir in [-1.0, 1.0]) {
          final shoulder = Offset(dir * s * 0.11, s * 0.14);
          final elbow = Offset(dir * s * 0.22, s * 0.15);
          final fist = Offset(dir * s * 0.20, s * (0.05 - 0.015 * wave));
          canvas.drawLine(shoulder, elbow, armPaint);
          canvas.drawLine(elbow, fist, armPaint);
          canvas.drawCircle(fist, s * 0.036, handPaint);
        }
        break;

      case MascotGesture.highFiveCheer:
        // Right arm raised high waving, left cheering out
        canvas.drawLine(
          Offset(-s * 0.11, s * 0.14),
          Offset(-s * 0.21, s * 0.08),
          armPaint,
        );
        final waveHand = Offset(s * (0.24 + 0.03 * wave), -s * 0.08);
        canvas.drawLine(Offset(s * 0.11, s * 0.11), waveHand, armPaint);
        canvas.drawCircle(waveHand, s * 0.04, handPaint);
        break;

      case MascotGesture.wingFlutterBounce:
        // Cheerful outstretched arms
        for (final dir in [-1.0, 1.0]) {
          final hand = Offset(dir * s * 0.21, s * (0.09 - 0.025 * wave));
          canvas.drawLine(Offset(dir * s * 0.11, s * 0.14), hand, armPaint);
          canvas.drawCircle(hand, s * 0.032, handPaint);
        }
        break;
    }
  }

  void _drawSparkles(Canvas canvas, double s, double phase) {
    final pulse = 0.65 + 0.35 * math.sin(phase * 4 * math.pi);
    final goldSparkle = Paint()
      ..color = FocusPathColors.highlightAmber.withValues(alpha: pulse);
    final mintSparkle = Paint()
      ..color = FocusPathColors.freshLeafGreen.withValues(alpha: pulse * 0.85);

    void drawFourPointStar(Offset center, double r, Paint paint) {
      final path = Path()
        ..moveTo(center.dx, center.dy - r)
        ..quadraticBezierTo(center.dx, center.dy, center.dx + r, center.dy)
        ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy + r)
        ..quadraticBezierTo(center.dx, center.dy, center.dx - r, center.dy)
        ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy - r)
        ..close();
      canvas.drawPath(path, paint);
    }

    drawFourPointStar(Offset(-s * 0.35, -s * 0.28), s * 0.055 * pulse, goldSparkle);
    drawFourPointStar(Offset(s * 0.37, -s * 0.22), s * 0.045 * pulse, goldSparkle);
    drawFourPointStar(Offset(-s * 0.32, s * 0.26), s * 0.038 * pulse, mintSparkle);
    drawFourPointStar(Offset(s * 0.34, s * 0.28), s * 0.042 * pulse, mintSparkle);
  }

  @override
  bool shouldRepaint(covariant _ChibiDragonflyPainter oldDelegate) {
    return oldDelegate.phase != phase || oldDelegate.gesture != gesture;
  }
}
