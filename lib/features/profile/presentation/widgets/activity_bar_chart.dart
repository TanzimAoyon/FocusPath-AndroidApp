import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/focuspath_colors.dart';

/// Custom bar chart mirroring `drawBars()` in `Frontend/app.js`
/// (`#dce8db` gridlines, `#58b368` rounded bars, `#738178` axis labels).
class ActivityBarChart extends StatelessWidget {
  const ActivityBarChart({
    super.key,
    required this.labels,
    required this.values,
    this.height = 175,
  });

  final List<String> labels;
  final List<int> values;
  final double height;

  @override
  Widget build(BuildContext context) {
    final fp = context.fp;
    return RepaintBoundary(
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(
          painter: _ActivityBarChartPainter(
            labels: labels,
            values: values,
            gridColor: fp.border,
            labelColor: fp.subtleMuted,
            barColor: fp.isDark
                ? FocusPathColors.darkAccentGreen
                : FocusPathColors.freshLeafGreen,
          ),
        ),
      ),
    );
  }
}

class _ActivityBarChartPainter extends CustomPainter {
  const _ActivityBarChartPainter({
    required this.labels,
    required this.values,
    required this.gridColor,
    required this.labelColor,
    required this.barColor,
  });

  final List<String> labels;
  final List<int> values;
  final Color gridColor;
  final Color labelColor;
  final Color barColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;

    const leftPad = 28.0;
    const rightPad = 8.0;
    const topPad = 10.0;
    const bottomPad = 26.0;

    final plotWidth = size.width - leftPad - rightPad;
    final plotHeight = size.height - topPad - bottomPad;
    if (plotWidth <= 0 || plotHeight <= 0) return;

    final maxVal = math.max(1, values.reduce(math.max));

    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;

    final barPaint = Paint()..color = barColor;

    final labelStyle = TextStyle(
      color: labelColor,
      fontSize: 10,
      fontWeight: FontWeight.w600,
    );

    for (var i = 0; i <= 3; i++) {
      final y = topPad + plotHeight - (plotHeight * i / 3);
      canvas.drawLine(
        Offset(leftPad, y),
        Offset(size.width - rightPad, y),
        gridPaint,
      );

      final tickText = TextPainter(
        text: TextSpan(
          text: '${(maxVal * i / 3).round()}',
          style: labelStyle,
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tickText.paint(canvas, Offset(2, y - tickText.height / 2));
    }

    final slotWidth = plotWidth / values.length;
    final barWidth = math.max(4.0, math.min(26.0, slotWidth * 0.56));
    final baselineY = topPad + plotHeight;

    for (var i = 0; i < values.length; i++) {
      final v = values[i];
      final barHeight = (v / maxVal) * plotHeight;
      final x = leftPad + (i * slotWidth) + (slotWidth - barWidth) / 2;

      if (barHeight > 0) {
        final rect = RRect.fromRectAndCorners(
          Rect.fromLTWH(x, baselineY - barHeight, barWidth, barHeight),
          topLeft: const Radius.circular(5),
          topRight: const Radius.circular(5),
        );
        canvas.drawRRect(rect, barPaint);
      }

      if (i < labels.length && labels[i].isNotEmpty) {
        final tp = TextPainter(
          text: TextSpan(text: labels[i], style: labelStyle),
          textDirection: TextDirection.ltr,
        )..layout();
        final labelX = (leftPad + i * slotWidth + slotWidth / 2 - tp.width / 2)
            .clamp(0.0, math.max(0.0, size.width - tp.width))
            .toDouble();
        tp.paint(canvas, Offset(labelX, baselineY + 8));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ActivityBarChartPainter oldDelegate) {
    return oldDelegate.values != values ||
        oldDelegate.labels != labels ||
        oldDelegate.gridColor != gridColor ||
        oldDelegate.labelColor != labelColor ||
        oldDelegate.barColor != barColor;
  }
}
