import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/focuspath_colors.dart';
import 'custom_avatar_model.dart';
import 'focuspath_components.dart';

/// Lightweight vector avatar renderer wrapped in `RepaintBoundary` (0 KB bitmaps).
class CustomAvatarRenderer extends StatelessWidget {
  const CustomAvatarRenderer({
    super.key,
    required this.config,
    this.size = 64,
  });

  final CustomAvatarConfig config;
  final double size;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: ClipOval(
        child: SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _LayeredAvatarPainter(config: config),
          ),
        ),
      ),
    );
  }
}

class _LayeredAvatarPainter extends CustomPainter {
  const _LayeredAvatarPainter({required this.config});

  final CustomAvatarConfig config;

  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width, size.height);
    final cx = size.width * 0.5;
    final cy = size.height * 0.5;

    final bgColor = CustomAvatarConfig.backgroundColors[config.backgroundColorIndex];
    final skin = CustomAvatarConfig.skinTones[config.skinToneIndex];
    final hair = CustomAvatarConfig.hairColors[config.hairColorIndex];
    final outfit = CustomAvatarConfig.outfitColors[config.outfitColorIndex];

    // 1. Circular backdrop
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = bgColor,
    );
    // Subtle lighter halo behind head
    canvas.drawCircle(
      Offset(cx, cy * 0.92),
      s * 0.38,
      Paint()..color = Colors.white.withValues(alpha: 0.16),
    );

    // 2. Back hair layer (for Ponytail / Bob / Curly Cloud)
    _drawBackHair(canvas, cx, cy, s, hair);

    // 3. Shoulders & outfit
    _drawOutfit(canvas, cx, cy, s, outfit);

    // 4. Neck
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx, cy + s * 0.20),
          width: s * 0.14,
          height: s * 0.14,
        ),
        Radius.circular(s * 0.05),
      ),
      Paint()..color = Color.lerp(skin, Colors.black, 0.08)!,
    );

    // 5. Ears
    final earPaint = Paint()..color = skin;
    canvas.drawCircle(Offset(cx - s * 0.21, cy + s * 0.01), s * 0.052, earPaint);
    canvas.drawCircle(Offset(cx + s * 0.21, cy + s * 0.01), s * 0.052, earPaint);

    // 6. Face shape (0: Round, 1: Oval, 2: Soft Square)
    final headCenter = Offset(cx, cy - s * 0.01);
    final skinPaint = Paint()..color = skin;
    switch (config.faceShapeIndex) {
      case 1: // Oval
        canvas.drawOval(
          Rect.fromCenter(
            center: headCenter,
            width: s * 0.40,
            height: s * 0.46,
          ),
          skinPaint,
        );
        break;
      case 2: // Soft square
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: headCenter,
              width: s * 0.42,
              height: s * 0.43,
            ),
            Radius.circular(s * 0.14),
          ),
          skinPaint,
        );
        break;
      default: // Round
        canvas.drawCircle(headCenter, s * 0.22, skinPaint);
        break;
    }

    // 7. Eyes, eyebrows, blush & friendly smile
    _drawExpression(canvas, headCenter, s);

    // 8. Front hairstyle
    _drawFrontHair(canvas, headCenter, s, hair);

    // 9. Accessories (0: None, 1: Glasses, 2: Headphones, 3: Headband, 4: Wizard Hat)
    _drawAccessory(canvas, headCenter, s);
  }

  void _drawBackHair(Canvas canvas, double cx, double cy, double s, Color hair) {
    final p = Paint()..color = hair;
    switch (config.hairStyleIndex) {
      case 1: // Classic Bob
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(cx, cy + s * 0.03),
              width: s * 0.50,
              height: s * 0.44,
            ),
            Radius.circular(s * 0.18),
          ),
          p,
        );
        break;
      case 3: // Ponytail
        canvas.drawCircle(Offset(cx + s * 0.22, cy - s * 0.08), s * 0.11, p);
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(cx + s * 0.27, cy + s * 0.04),
            width: s * 0.12,
            height: s * 0.22,
          ),
          p,
        );
        break;
      case 4: // Curly Cloud
        for (final off in [
          Offset(-0.22, -0.10),
          Offset(0.22, -0.10),
          Offset(-0.24, 0.04),
          Offset(0.24, 0.04),
          Offset(-0.15, -0.22),
          Offset(0.15, -0.22),
          Offset(0.0, -0.25),
        ]) {
          canvas.drawCircle(
            Offset(cx + off.dx * s, cy + off.dy * s),
            s * 0.11,
            p,
          );
        }
        break;
    }
  }

  void _drawOutfit(Canvas canvas, double cx, double cy, double s, Color outfit) {
    final bodyPaint = Paint()..color = outfit;
    final accentPaint = Paint()
      ..color = Color.lerp(outfit, Colors.white, 0.28)!;

    // Rounded shoulders
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx, cy + s * 0.44),
          width: s * 0.68,
          height: s * 0.42,
        ),
        Radius.circular(s * 0.20),
      ),
      bodyPaint,
    );

    switch (config.outfitStyleIndex) {
      case 0: // Hoodie with drawstrings
        final stringPaint = Paint()
          ..color = Colors.white.withValues(alpha: 0.85)
          ..strokeWidth = math.max(1.2, s * 0.02)
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(
          Offset(cx - s * 0.06, cy + s * 0.27),
          Offset(cx - s * 0.06, cy + s * 0.41),
          stringPaint,
        );
        canvas.drawLine(
          Offset(cx + s * 0.06, cy + s * 0.27),
          Offset(cx + s * 0.06, cy + s * 0.41),
          stringPaint,
        );
        break;
      case 1: // Sweater crew stripe
        canvas.drawRect(
          Rect.fromCenter(
            center: Offset(cx, cy + s * 0.39),
            width: s * 0.62,
            height: s * 0.055,
          ),
          accentPaint,
        );
        break;
      case 2: // Collar shirt
        final collarPath = Path()
          ..moveTo(cx - s * 0.10, cy + s * 0.25)
          ..lineTo(cx, cy + s * 0.34)
          ..lineTo(cx + s * 0.10, cy + s * 0.25)
          ..close();
        canvas.drawPath(collarPath, Paint()..color = Colors.white);
        break;
      case 3: // Scholar Cape with gold clasp
        canvas.drawCircle(
          Offset(cx, cy + s * 0.30),
          s * 0.036,
          Paint()..color = FocusPathColors.highlightAmber,
        );
        break;
    }
  }

  void _drawExpression(Canvas canvas, Offset head, double s) {
    final eyeY = head.dy + s * 0.01;
    final eyeDist = s * 0.088;
    final dark = Paint()..color = const Color(0xFF1F2421);
    final white = Paint()..color = Colors.white;
    final stroke = Paint()
      ..color = const Color(0xFF1F2421)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.6, s * 0.024)
      ..strokeCap = StrokeCap.round;

    // Soft cheek blush
    final blush = Paint()..color = const Color(0x4DFF8A80);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(head.dx - s * 0.13, head.dy + s * 0.065),
        width: s * 0.075,
        height: s * 0.04,
      ),
      blush,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(head.dx + s * 0.13, head.dy + s * 0.065),
        width: s * 0.075,
        height: s * 0.04,
      ),
      blush,
    );

    for (final dir in [-1.0, 1.0]) {
      final ex = head.dx + dir * eyeDist;
      if (config.eyeStyleIndex == 1) {
        // Happy curved arcs
        canvas.drawArc(
          Rect.fromCenter(
            center: Offset(ex, eyeY + s * 0.01),
            width: s * 0.075,
            height: s * 0.055,
          ),
          math.pi * 1.12,
          math.pi * 0.76,
          false,
          stroke,
        );
      } else if (config.eyeStyleIndex == 3 && dir > 0) {
        // Wink right eye
        canvas.drawArc(
          Rect.fromCenter(
            center: Offset(ex, eyeY + s * 0.01),
            width: s * 0.075,
            height: s * 0.05,
          ),
          math.pi * 1.12,
          math.pi * 0.76,
          false,
          stroke,
        );
      } else {
        // Bright round or focused eyes
        final r = config.eyeStyleIndex == 2 ? s * 0.032 : s * 0.038;
        canvas.drawCircle(Offset(ex, eyeY), r, dark);
        canvas.drawCircle(
          Offset(ex - r * 0.3, eyeY - r * 0.3),
          r * 0.36,
          white,
        );
        if (config.eyeStyleIndex == 2) {
          // Focused brow
          canvas.drawLine(
            Offset(ex - s * 0.04, eyeY - s * 0.055),
            Offset(ex + s * 0.04, eyeY - s * 0.045),
            stroke,
          );
        }
      }
    }

    // Smile
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(head.dx, head.dy + s * 0.085),
        width: s * 0.12,
        height: s * 0.07,
      ),
      0.16 * math.pi,
      0.68 * math.pi,
      false,
      stroke,
    );
  }

  void _drawFrontHair(Canvas canvas, Offset head, double s, Color hair) {
    final p = Paint()..color = hair;
    switch (config.hairStyleIndex) {
      case 0: // Fluffy Crop
        canvas.drawArc(
          Rect.fromCenter(
            center: Offset(head.dx, head.dy - s * 0.03),
            width: s * 0.46,
            height: s * 0.42,
          ),
          math.pi,
          math.pi,
          true,
          p,
        );
        canvas.drawCircle(Offset(head.dx - s * 0.11, head.dy - s * 0.17), s * 0.08, p);
        canvas.drawCircle(Offset(head.dx + s * 0.02, head.dy - s * 0.19), s * 0.09, p);
        canvas.drawCircle(Offset(head.dx + s * 0.13, head.dy - s * 0.16), s * 0.075, p);
        break;
      case 1: // Classic Bob bangs
        canvas.drawArc(
          Rect.fromCenter(
            center: Offset(head.dx, head.dy - s * 0.02),
            width: s * 0.47,
            height: s * 0.43,
          ),
          math.pi,
          math.pi,
          true,
          p,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(head.dx, head.dy - s * 0.13),
              width: s * 0.42,
              height: s * 0.11,
            ),
            Radius.circular(s * 0.05),
          ),
          p,
        );
        break;
      case 2: // Spiky
        final path = Path()
          ..moveTo(head.dx - s * 0.22, head.dy - s * 0.06)
          ..lineTo(head.dx - s * 0.20, head.dy - s * 0.26)
          ..lineTo(head.dx - s * 0.08, head.dy - s * 0.19)
          ..lineTo(head.dx, head.dy - s * 0.30)
          ..lineTo(head.dx + s * 0.09, head.dy - s * 0.19)
          ..lineTo(head.dx + s * 0.21, head.dy - s * 0.25)
          ..lineTo(head.dx + s * 0.22, head.dy - s * 0.06)
          ..close();
        canvas.drawPath(path, p);
        break;
      case 3: // Ponytail smooth crown
      case 5: // Side Part
        canvas.drawArc(
          Rect.fromCenter(
            center: Offset(head.dx, head.dy - s * 0.03),
            width: s * 0.46,
            height: s * 0.42,
          ),
          math.pi,
          math.pi,
          true,
          p,
        );
        if (config.hairStyleIndex == 5) {
          canvas.drawOval(
            Rect.fromCenter(
              center: Offset(head.dx - s * 0.06, head.dy - s * 0.14),
              width: s * 0.26,
              height: s * 0.11,
            ),
            p,
          );
        }
        break;
      case 4: // Curly Cloud top puffs
        for (final dx in [-0.14, -0.04, 0.06, 0.15]) {
          canvas.drawCircle(
            Offset(head.dx + dx * s, head.dy - s * 0.18),
            s * 0.085,
            p,
          );
        }
        break;
    }
  }

  void _drawAccessory(Canvas canvas, Offset head, double s) {
    switch (config.accessoryIndex) {
      case 1: // Glasses
        final frame = Paint()
          ..color = const Color(0xFF20372D)
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.5, s * 0.024);
        final lens = Paint()..color = Colors.white.withValues(alpha: 0.22);
        final eyeY = head.dy + s * 0.01;
        for (final dir in [-1.0, 1.0]) {
          final c = Offset(head.dx + dir * s * 0.092, eyeY);
          canvas.drawCircle(c, s * 0.068, lens);
          canvas.drawCircle(c, s * 0.068, frame);
        }
        canvas.drawLine(
          Offset(head.dx - s * 0.024, eyeY),
          Offset(head.dx + s * 0.024, eyeY),
          frame,
        );
        break;

      case 2: // Headphones
        final band = Paint()
          ..color = FocusPathColors.primaryGreen
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(2.5, s * 0.042)
          ..strokeCap = StrokeCap.round;
        canvas.drawArc(
          Rect.fromCenter(
            center: Offset(head.dx, head.dy - s * 0.01),
            width: s * 0.50,
            height: s * 0.49,
          ),
          math.pi * 1.06,
          math.pi * 0.88,
          false,
          band,
        );
        final cupPaint = Paint()..color = FocusPathColors.deepForestGreen;
        for (final dir in [-1.0, 1.0]) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(
                center: Offset(head.dx + dir * s * 0.24, head.dy + s * 0.02),
                width: s * 0.075,
                height: s * 0.14,
              ),
              Radius.circular(s * 0.03),
            ),
            cupPaint,
          );
        }
        break;

      case 3: // Headband
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(head.dx, head.dy - s * 0.12),
              width: s * 0.45,
              height: s * 0.06,
            ),
            Radius.circular(s * 0.03),
          ),
          Paint()..color = FocusPathColors.highlightAmber,
        );
        break;

      case 4: // Wizard Hat
        final hatFill = Paint()..color = const Color(0xFF284635);
        final brim = Rect.fromCenter(
          center: Offset(head.dx, head.dy - s * 0.19),
          width: s * 0.56,
          height: s * 0.085,
        );
        final cone = Path()
          ..moveTo(head.dx - s * 0.20, head.dy - s * 0.19)
          ..lineTo(head.dx + s * 0.04, head.dy - s * 0.45)
          ..lineTo(head.dx + s * 0.20, head.dy - s * 0.19)
          ..close();
        canvas.drawPath(cone, hatFill);
        canvas.drawOval(brim, hatFill);
        // Gold hat ribbon
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(head.dx, head.dy - s * 0.21),
              width: s * 0.36,
              height: s * 0.04,
            ),
            Radius.circular(s * 0.02),
          ),
          Paint()..color = FocusPathColors.highlightAmber,
        );
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _LayeredAvatarPainter oldDelegate) {
    return oldDelegate.config != config;
  }
}

/// Interactive Duolingo-style Avatar Maker panel embedded inside Profile editing.
class CustomAvatarEditor extends StatefulWidget {
  const CustomAvatarEditor({
    super.key,
    required this.initialConfig,
    required this.onChanged,
  });

  final CustomAvatarConfig initialConfig;
  final ValueChanged<CustomAvatarConfig> onChanged;

  @override
  State<CustomAvatarEditor> createState() => _CustomAvatarEditorState();
}

class _CustomAvatarEditorState extends State<CustomAvatarEditor> {
  late CustomAvatarConfig _config;
  int _sectionIndex = 0;

  static const _sections = [
    ('Face', Icons.face_outlined),
    ('Hair', Icons.content_cut_rounded),
    ('Eyes', Icons.visibility_outlined),
    ('Gear', Icons.headphones_outlined),
    ('Outfit', Icons.checkroom_outlined),
    ('Backdrop', Icons.palette_outlined),
  ];

  @override
  void initState() {
    super.initState();
    _config = widget.initialConfig;
  }

  void _update(CustomAvatarConfig next) {
    setState(() => _config = next);
    widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final fp = context.fp;
    final theme = Theme.of(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: fp.readonlySurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: fp.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: FocusPathColors.freshLeafGreen,
                    width: 2,
                  ),
                ),
                child: CustomAvatarRenderer(config: _config, size: 76),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Custom Avatar Maker',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Lightweight vector portrait with web-safe fallback.',
                      style: theme.textTheme.bodySmall?.copyWith(fontSize: 11.5),
                    ),
                    const SizedBox(height: 8),
                    FocusPathButton(
                      label: 'Randomize',
                      icon: Icons.casino_outlined,
                      variant: FocusPathButtonVariant.secondary,
                      compact: true,
                      onPressed: () => _update(CustomAvatarConfig.random()),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var i = 0; i < _sections.length; i++)
                InkWell(
                  onTap: () => setState(() => _sectionIndex = i),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: _sectionIndex == i ? fp.paleSage : fp.card,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _sectionIndex == i
                            ? FocusPathColors.freshLeafGreen
                            : fp.border,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _sections[i].$2,
                          size: 13.5,
                          color: _sectionIndex == i
                              ? fp.accentGreen
                              : fp.mutedInk,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _sections[i].$1,
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontSize: 11,
                            letterSpacing: 0.1,
                            color: _sectionIndex == i ? fp.accentGreen : fp.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          _buildSectionControls(context),
        ],
      ),
    );
  }

  Widget _buildSectionControls(BuildContext context) {
    switch (_sectionIndex) {
      case 0: // Face (Skin tone + Face shape)
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _SwatchRow(
              label: 'Skin tone',
              colors: CustomAvatarConfig.skinTones,
              selectedIndex: _config.skinToneIndex,
              onSelect: (i) => _update(_config.copyWith(skinToneIndex: i)),
            ),
            const SizedBox(height: 10),
            _OptionChipRow(
              label: 'Face shape',
              options: CustomAvatarConfig.faceShapes,
              selectedIndex: _config.faceShapeIndex,
              onSelect: (i) => _update(_config.copyWith(faceShapeIndex: i)),
            ),
          ],
        );

      case 1: // Hair (Style + Color)
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _OptionChipRow(
              label: 'Hairstyle',
              options: CustomAvatarConfig.hairStyles,
              selectedIndex: _config.hairStyleIndex,
              onSelect: (i) => _update(_config.copyWith(hairStyleIndex: i)),
            ),
            const SizedBox(height: 10),
            _SwatchRow(
              label: 'Hair color',
              colors: CustomAvatarConfig.hairColors,
              selectedIndex: _config.hairColorIndex,
              onSelect: (i) => _update(_config.copyWith(hairColorIndex: i)),
            ),
          ],
        );

      case 2: // Eyes / Expression
        return _OptionChipRow(
          label: 'Expression',
          options: CustomAvatarConfig.eyeStyles,
          selectedIndex: _config.eyeStyleIndex,
          onSelect: (i) => _update(_config.copyWith(eyeStyleIndex: i)),
        );

      case 3: // Accessories
        return _OptionChipRow(
          label: 'Accessory',
          options: CustomAvatarConfig.accessories,
          selectedIndex: _config.accessoryIndex,
          onSelect: (i) => _update(_config.copyWith(accessoryIndex: i)),
        );

      case 4: // Outfit
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _OptionChipRow(
              label: 'Outfit style',
              options: CustomAvatarConfig.outfitStyles,
              selectedIndex: _config.outfitStyleIndex,
              onSelect: (i) => _update(_config.copyWith(outfitStyleIndex: i)),
            ),
            const SizedBox(height: 10),
            _SwatchRow(
              label: 'Outfit color',
              colors: CustomAvatarConfig.outfitColors,
              selectedIndex: _config.outfitColorIndex,
              onSelect: (i) => _update(_config.copyWith(outfitColorIndex: i)),
            ),
          ],
        );

      default: // Backdrop
        return _SwatchRow(
          label: 'Background color',
          colors: CustomAvatarConfig.backgroundColors,
          selectedIndex: _config.backgroundColorIndex,
          onSelect: (i) => _update(_config.copyWith(backgroundColorIndex: i)),
        );
    }
  }
}

class _SwatchRow extends StatelessWidget {
  const _SwatchRow({
    required this.label,
    required this.colors,
    required this.selectedIndex,
    required this.onSelect,
  });

  final String label;
  final List<Color> colors;
  final int selectedIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final fp = context.fp;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w800,
                fontSize: 11.5,
              ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < colors.length; i++)
              InkWell(
                onTap: () => onSelect(i),
                borderRadius: BorderRadius.circular(18),
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: colors[i],
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: selectedIndex == i
                          ? FocusPathColors.freshLeafGreen
                          : fp.border,
                      width: selectedIndex == i ? 3 : 1.5,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _OptionChipRow extends StatelessWidget {
  const _OptionChipRow({
    required this.label,
    required this.options,
    required this.selectedIndex,
    required this.onSelect,
  });

  final String label;
  final List<String> options;
  final int selectedIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final fp = context.fp;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w800,
                fontSize: 11.5,
              ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (var i = 0; i < options.length; i++)
              InkWell(
                onTap: () => onSelect(i),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: selectedIndex == i ? fp.paleSage : fp.card,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: selectedIndex == i
                          ? FocusPathColors.freshLeafGreen
                          : fp.border,
                    ),
                  ),
                  child: Text(
                    options[i],
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontSize: 11.5,
                      letterSpacing: 0.1,
                      color: selectedIndex == i ? fp.accentGreen : fp.ink,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
