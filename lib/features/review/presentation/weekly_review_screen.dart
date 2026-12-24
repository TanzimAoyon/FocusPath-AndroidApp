import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/focuspath_colors.dart';
import '../../../core/widgets/focuspath_components.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../coaching/domain/focus_coaching_engine.dart';
import '../../roadmap/domain/roadmap_stage.dart';
import '../../roadmap/presentation/stage_lesson_screen.dart';

/// Visual Weekly Focus Performance screen (ZERO manual typing boxes, ZERO checkboxes).
///
/// Built with lightweight `CustomPainter` charts wrapped in `RepaintBoundary`
/// for smooth 60fps rendering on low-end Android devices in both Light & Dark themes.
class WeeklyReviewScreen extends ConsumerWidget {
  const WeeklyReviewScreen({
    super.key,
    this.nowOverride,
  });

  final DateTime? nowOverride;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appState = ref.watch(
      authControllerProvider.select((s) => s.appState),
    );
    final stats = FocusCoachingEngine.computeWeeklyStats(
      appState,
      now: nowOverride,
    );
    final theme = Theme.of(context);
    final fp = context.fp;
    final totalTimeLabel = stats.totalFocusMinutes >= 60
        ? '${(stats.totalFocusMinutes / 60).toStringAsFixed(1)}h'
        : '${stats.totalFocusMinutes}m';
    final reviewStageUnlocked = RoadmapStage.isUnlocked(6, appState.activeGoal);

    return Scaffold(
      backgroundColor: fp.canvas,
      appBar: AppBar(
        backgroundColor: fp.canvas,
        title: const Text('Weekly Review'),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          8,
          16,
          32 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          const FocusPathHeroBanner(
            eyebrow: 'WEEKLY PERFORMANCE',
            title: 'Your focus rhythm at a glance.',
            description:
                'Automatically tracked from your completed Focus Shield blocks, Practice sessions, and To-Dos—no journaling required.',
            icon: Icons.bar_chart_rounded,
          ),
          const SizedBox(height: 16),

          // Weekly Mon-Sun focus minutes bar & trend chart
          FocusPathCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.show_chart_rounded,
                      size: 20,
                      color: fp.accentGreen,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Weekly Focus Minutes (Mon–Sun)',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    FocusPathBadge(
                      label: '${stats.totalFocusMinutes} min',
                      icon: Icons.timer_outlined,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Daily focus & practice minutes with your 7-day trend line.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 14),
                RepaintBoundary(
                  child: SizedBox(
                    height: 175,
                    width: double.infinity,
                    child: CustomPaint(
                      painter: _WeeklyFocusBarTrendPainter(
                        points: stats.dailyPoints,
                        isDark: fp.isDark,
                        barColor: FocusPathColors.freshLeafGreen,
                        todayBarColor: FocusPathColors.primaryGreen,
                        trendColor: FocusPathColors.highlightAmber,
                        gridColor: fp.border,
                        labelColor: fp.mutedInk,
                        inkColor: fp.ink,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Key stat cards (2x2 responsive grid)
          Row(
            children: [
              Expanded(
                child: _WeeklyStatTile(
                  icon: Icons.schedule_rounded,
                  iconColor: fp.accentGreen,
                  value: totalTimeLabel,
                  title: 'Total focus time',
                  subtitle: '${stats.totalFocusMinutes} min this week',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _WeeklyStatTile(
                  icon: Icons.shield_outlined,
                  iconColor: FocusPathColors.primaryGreen,
                  value: '${stats.completedFocusSessions}',
                  title: 'Completed vs abandoned',
                  subtitle:
                      '${stats.completedFocusSessions} done · ${stats.abandonedFocusSessions} early exit',
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _WeeklyStatTile(
                  icon: Icons.task_alt_rounded,
                  iconColor: fp.accentGreen,
                  value: '${stats.totalTasksAndPractices}',
                  title: 'Tasks & practices',
                  subtitle:
                      '${stats.completedTasks} tasks · ${stats.completedPractices} practices',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _WeeklyStatTile(
                  icon: Icons.local_fire_department_rounded,
                  iconColor: FocusPathColors.streakForeground,
                  value: '${stats.activeDaysThisWeek}/7',
                  title: 'Streak consistency',
                  subtitle: '${stats.currentStreak}-day active streak',
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Peak Focus Time-of-Day Breakdown
          FocusPathCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.wb_twilight_rounded,
                      size: 20,
                      color: FocusPathColors.streakForeground,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Peak Focus Time-of-Day Breakdown',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (stats.peakReport.peakWindow != null)
                      FocusPathBadge(
                        label: stats.peakReport.peakWindow!.label,
                        icon: Icons.bolt_rounded,
                        backgroundColor: FocusPathColors.streakBackground,
                        foregroundColor: FocusPathColors.streakForeground,
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  stats.peakReport.recommendation,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: fp.ink,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 14),
                RepaintBoundary(
                  child: Column(
                    children: [
                      for (final bucket in stats.peakReport.buckets) ...[
                        _DayPartBreakdownBar(
                          bucket: bucket,
                          isPeak: stats.peakReport.peakWindow == bucket.window,
                        ),
                        const SizedBox(height: 9),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Direct handoff to Weekend Review & Improve coaching
          FocusPathCard(
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: FocusPathColors.paleSage,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: const Icon(
                    Icons.autorenew_rounded,
                    color: FocusPathColors.webDeepGreen,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Automated Weekend Review',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        reviewStageUnlocked
                            ? 'Inspect your weekend recap and goal-specific AI adjustments.'
                            : 'Unlocks in Stage 7 when your mid-term milestone reaches 60%.',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                FocusPathButton(
                  label: 'Open',
                  compact: true,
                  variant: FocusPathButtonVariant.secondary,
                  onPressed: reviewStageUnlocked
                      ? () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const StageLessonScreen(
                                stageIndex: 6,
                              ),
                            ),
                          )
                      : null,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WeeklyStatTile extends StatelessWidget {
  const _WeeklyStatTile({
    required this.icon,
    required this.iconColor,
    required this.value,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final Color iconColor;
  final String value;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fp = context.fp;
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: fp.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: fp.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 17, color: iconColor),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: fp.mutedInk,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w900,
              color: fp.ink,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              fontSize: 11.5,
              color: fp.mutedInk,
            ),
          ),
        ],
      ),
    );
  }
}

class _DayPartBreakdownBar extends StatelessWidget {
  const _DayPartBreakdownBar({
    required this.bucket,
    required this.isPeak,
  });

  final DayPartStats bucket;
  final bool isPeak;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fp = context.fp;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${bucket.window.label} · ${bucket.window.timeRange}',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: fp.ink,
                ),
              ),
            ),
            Text(
              bucket.totalAttempts == 0
                  ? '0 sessions'
                  : '${bucket.completionPercent}% (${bucket.totalMinutes}m)',
              style: theme.textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: isPeak ? fp.accentGreen : fp.mutedInk,
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        FocusPathProgressBar(
          value: bucket.completionRate,
          height: 8,
          fillColor: isPeak
              ? FocusPathColors.highlightAmber
              : FocusPathColors.freshLeafGreen,
        ),
      ],
    );
  }
}

/// Featherweight `CustomPainter` rendering Mon–Sun focus minute bars + smooth trend polyline.
class _WeeklyFocusBarTrendPainter extends CustomPainter {
  const _WeeklyFocusBarTrendPainter({
    required this.points,
    required this.isDark,
    required this.barColor,
    required this.todayBarColor,
    required this.trendColor,
    required this.gridColor,
    required this.labelColor,
    required this.inkColor,
  });

  final List<DailyFocusPoint> points;
  final bool isDark;
  final Color barColor;
  final Color todayBarColor;
  final Color trendColor;
  final Color gridColor;
  final Color labelColor;
  final Color inkColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;

    const topPadding = 22.0;
    const bottomLabelHeight = 26.0;
    final chartHeight =
        math.max(40.0, size.height - topPadding - bottomLabelHeight);
    final maxMinutes = math.max(
      30,
      points.fold<int>(0, (m, p) => math.max(m, p.minutes)),
    );

    // Subtle horizontal grid lines
    final gridPaint = Paint()
      ..color = gridColor.withValues(alpha: isDark ? 0.45 : 0.65)
      ..strokeWidth = 1;
    for (var g = 0; g <= 2; g++) {
      final y = topPadding + (chartHeight * (g / 2));
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final slotWidth = size.width / points.length;
    final barWidth = math.min(26.0, slotWidth * 0.48);
    final trendPoints = <Offset>[];

    for (var i = 0; i < points.length; i++) {
      final pt = points[i];
      final cx = slotWidth * i + (slotWidth / 2);
      final ratio = (pt.minutes / maxMinutes).clamp(0.0, 1.0);
      final barHeight = pt.minutes == 0 ? 5.0 : math.max(8.0, chartHeight * ratio);
      final topY = topPadding + chartHeight - barHeight;

      final barRect = RRect.fromRectAndCorners(
        Rect.fromLTWH(cx - (barWidth / 2), topY, barWidth, barHeight),
        topLeft: const Radius.circular(7),
        topRight: const Radius.circular(7),
      );
      final fillPaint = Paint()
        ..color = pt.minutes == 0
            ? gridColor.withValues(alpha: 0.6)
            : (pt.isToday ? todayBarColor : barColor);
      canvas.drawRRect(barRect, fillPaint);

      trendPoints.add(Offset(cx, topY));

      // Minute label above non-zero bars
      if (pt.minutes > 0) {
        final minTp = TextPainter(
          text: TextSpan(
            text: '${pt.minutes}m',
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
              color: inkColor,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        minTp.paint(
          canvas,
          Offset(cx - (minTp.width / 2), math.max(0, topY - 15)),
        );
      }

      // Weekday label below baseline
      final dayTp = TextPainter(
        text: TextSpan(
          text: pt.weekdayLabel,
          style: TextStyle(
            fontSize: 11,
            fontWeight: pt.isToday ? FontWeight.w900 : FontWeight.w700,
            color: pt.isToday ? todayBarColor : labelColor,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      dayTp.paint(
        canvas,
        Offset(cx - (dayTp.width / 2), topPadding + chartHeight + 8),
      );
    }

    // Smooth amber trend polyline connecting bar tops
    if (trendPoints.length >= 2) {
      final trendPath = Path()..moveTo(trendPoints.first.dx, trendPoints.first.dy);
      for (var i = 1; i < trendPoints.length; i++) {
        final prev = trendPoints[i - 1];
        final curr = trendPoints[i];
        final midX = (prev.dx + curr.dx) / 2;
        trendPath.cubicTo(midX, prev.dy, midX, curr.dy, curr.dx, curr.dy);
      }
      final trendPaint = Paint()
        ..color = trendColor.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round;
      canvas.drawPath(trendPath, trendPaint);

      final dotPaint = Paint()..color = trendColor;
      for (final p in trendPoints) {
        canvas.drawCircle(p, 3.0, dotPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _WeeklyFocusBarTrendPainter oldDelegate) {
    return oldDelegate.points != points || oldDelegate.isDark != isDark;
  }
}
