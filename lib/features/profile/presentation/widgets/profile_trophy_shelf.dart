import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/focuspath_colors.dart';
import '../../../../core/widgets/focuspath_components.dart';
import '../../domain/progression_badges.dart';

/// Duolingo-style multi-tier Trophy Shelf, Personal Records strip, and
/// pin-to-profile badge detail sheet.
class ProfileTrophyShelf extends StatelessWidget {
  const ProfileTrophyShelf({
    super.key,
    required this.report,
    required this.pinnedBadgeId,
    required this.onPinBadge,
  });

  final ProgressionTrophyReport report;
  final String? pinnedBadgeId;
  final ValueChanged<String?> onPinBadge;

  static (Color bg, Color border, Color fg) tierPalette(
    BadgeTier tier, {
    required bool isDark,
  }) {
    return switch (tier) {
      BadgeTier.locked => (
          isDark ? FocusPathColors.darkSubtleSurface : const Color(0xFFF1F4F0),
          isDark ? FocusPathColors.darkBorder : FocusPathColors.borderLine,
          isDark ? FocusPathColors.darkSubtleMuted : FocusPathColors.subtleMuted,
        ),
      BadgeTier.bronze => (
          isDark ? const Color(0xFF332419) : const Color(0xFFFFF1E4),
          isDark ? const Color(0xFF7B5233) : const Color(0xFFE0B28B),
          isDark ? const Color(0xFFE5A46F) : const Color(0xFFA05B28),
        ),
      BadgeTier.silver => (
          isDark ? const Color(0xFF232C32) : const Color(0xFFF0F4F7),
          isDark ? const Color(0xFF5A6B78) : const Color(0xFFC5D0D8),
          isDark ? const Color(0xFFC4D4E0) : const Color(0xFF4F6270),
        ),
      BadgeTier.gold => (
          isDark ? const Color(0xFF382D14) : const Color(0xFFFFF6D6),
          isDark ? const Color(0xFF8C6E25) : const Color(0xFFF0CF68),
          isDark ? const Color(0xFFF7CE5B) : const Color(0xFFB57C0B),
        ),
      BadgeTier.diamond => (
          isDark ? const Color(0xFF172D38) : const Color(0xFFE6F6FC),
          isDark ? const Color(0xFF2E6B84) : const Color(0xFF9AD5EB),
          isDark ? const Color(0xFF6DD0F5) : const Color(0xFF0E7490),
        ),
      BadgeTier.emerald => (
          isDark ? const Color(0xFF173424) : const Color(0xFFE3F7E9),
          isDark ? const Color(0xFF388255) : const Color(0xFF8CD3A0),
          isDark ? const Color(0xFF76DE90) : const Color(0xFF1F7A42),
        ),
    };
  }

  void _openBadgeDetail(BuildContext context, ProgressionBadge badge) {
    final isPinned = pinnedBadgeId == badge.id;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        final fp = sheetCtx.fp;
        final theme = Theme.of(sheetCtx);
        final (bg, border, fg) = tierPalette(badge.tier, isDark: fp.isDark);
        const tierNames = ['Bronze', 'Silver', 'Gold', 'Diamond', 'Emerald'];

        return SafeArea(
          child: Container(
            decoration: BoxDecoration(
              color: fp.card,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: fp.border,
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: bg,
                          shape: BoxShape.circle,
                          border: Border.all(color: border, width: 2),
                        ),
                        alignment: Alignment.center,
                        child: Icon(badge.icon, size: 28, color: fg),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              badge.title,
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(height: 4),
                            FocusPathBadge(
                              label: '${badge.tier.label} tier',
                              backgroundColor: bg,
                              foregroundColor: fg,
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(sheetCtx).pop(),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(badge.description, style: theme.textTheme.bodyMedium),
                  const SizedBox(height: 14),
                  FocusPathProgressBar(
                    value: badge.progressToNext,
                    fillColor: badge.isUnlocked ? fg : FocusPathColors.freshLeafGreen,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    badge.progressLabel,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'TIER MILESTONES',
                    style: theme.textTheme.labelSmall?.copyWith(
                      letterSpacing: 1.2,
                      color: fp.accentGreen,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (var i = 0; i < badge.thresholds.length; i++)
                        _TierMilestoneChip(
                          label:
                              '${tierNames[i]} · ${badge.thresholds[i]} ${badge.unitLabel}',
                          achieved: badge.currentValue >= badge.thresholds[i],
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  if (badge.isUnlocked)
                    FocusPathButton(
                      label: isPinned ? 'Unpin from profile' : 'Pin to profile',
                      icon: isPinned
                          ? Icons.push_pin_rounded
                          : Icons.push_pin_outlined,
                      variant: isPinned
                          ? FocusPathButtonVariant.secondary
                          : FocusPathButtonVariant.primary,
                      expand: true,
                      onPressed: () {
                        onPinBadge(isPinned ? null : badge.id);
                        Navigator.of(sheetCtx).pop();
                      },
                    )
                  else
                    Text(
                      'Unlock Bronze tier (${badge.thresholds.first} ${badge.unitLabel}) to pin this badge to your profile.',
                      style: theme.textTheme.bodySmall,
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fp = context.fp;
    final records = report.records;

    return FocusPathCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.emoji_events_outlined,
                size: 20,
                color: fp.streakFg,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Trophy Shelf',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              FocusPathBadge(
                label: '${report.unlockedCount}/${report.badges.length} unlocked',
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Tap any badge to view all 5 tiers or pin an unlocked trophy to your profile.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              const spacing = 10.0;
              final tileWidth = (constraints.maxWidth - spacing) / 2;
              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: report.badges.map((badge) {
                  final (bg, border, fg) =
                      tierPalette(badge.tier, isDark: fp.isDark);
                  final isPinned = pinnedBadgeId == badge.id;

                  return SizedBox(
                    width: tileWidth,
                    child: InkWell(
                      onTap: () => _openBadgeDetail(context, badge),
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: fp.subtleSurface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: isPinned
                                ? FocusPathColors.freshLeafGreen
                                : border,
                            width: isPinned ? 1.8 : 1,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    color: bg,
                                    shape: BoxShape.circle,
                                    border: Border.all(color: border),
                                  ),
                                  alignment: Alignment.center,
                                  child: Icon(badge.icon, size: 19, color: fg),
                                ),
                                const Spacer(),
                                if (isPinned)
                                  Icon(
                                    Icons.push_pin_rounded,
                                    size: 15,
                                    color: fp.accentGreen,
                                  )
                                else
                                  Text(
                                    badge.tier.label,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      fontSize: 10,
                                      color: fg,
                                      letterSpacing: 0.4,
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Text(
                              badge.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 6),
                            FocusPathProgressBar(
                              value: badge.progressToNext,
                              height: 6,
                              fillColor: badge.isUnlocked
                                  ? fg
                                  : FocusPathColors.freshLeafGreen,
                            ),
                            const SizedBox(height: 5),
                            Text(
                              badge.progressLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
          const SizedBox(height: 16),
          Text(
            'PERSONAL RECORDS',
            style: theme.textTheme.labelSmall?.copyWith(
              fontSize: 10.5,
              letterSpacing: 1.2,
              color: fp.accentGreen,
            ),
          ),
          const SizedBox(height: 8),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
            childAspectRatio: 2.35,
            children: [
              _RecordPill(
                label: 'Best streak',
                value: '${records.bestStreak}d',
              ),
              _RecordPill(
                label: 'Longest focus',
                value: '${records.longestFocusMinutes}m',
              ),
              _RecordPill(
                label: 'Focus minutes',
                value: '${records.totalFocusMinutes}m',
              ),
              _RecordPill(
                label: 'Peak day',
                value: '${records.peakDayActivities} logs',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TierMilestoneChip extends StatelessWidget {
  const _TierMilestoneChip({
    required this.label,
    required this.achieved,
  });

  final String label;
  final bool achieved;

  @override
  Widget build(BuildContext context) {
    final fp = context.fp;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: achieved ? fp.paleSage : fp.subtleSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: achieved ? FocusPathColors.freshLeafGreen : fp.border,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            achieved
                ? Icons.check_circle_rounded
                : Icons.radio_button_unchecked_rounded,
            size: 14,
            color: achieved ? fp.accentGreen : fp.subtleMuted,
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  fontSize: 11,
                  letterSpacing: 0.2,
                  color: achieved ? fp.accentGreen : fp.mutedInk,
                ),
          ),
        ],
      ),
    );
  }
}

class _RecordPill extends StatelessWidget {
  const _RecordPill({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final fp = context.fp;
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: fp.subtleSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: fp.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w900,
            ),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
          ),
        ],
      ),
    );
  }
}
