import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/focuspath_colors.dart';

/// Compact Streak (`🔥 X`) and XP (`⭐ X XP`) pills shown in the top AppBar.
class TopStatusPills extends StatelessWidget {
  const TopStatusPills({
    super.key,
    required this.streak,
    required this.xp,
  });

  final int streak;
  final int xp;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _StatusPill(
          backgroundColor: FocusPathColors.streakBackground,
          borderColor: FocusPathColors.streakBorder,
          foregroundColor: FocusPathColors.streakForeground,
          icon: Icons.local_fire_department_rounded,
          label: '$streak',
          tooltip: '$streak day streak',
        ),
        const SizedBox(width: 8),
        _StatusPill(
          backgroundColor: FocusPathColors.xpBackground,
          borderColor: FocusPathColors.xpBorder,
          foregroundColor: FocusPathColors.xpForeground,
          icon: Icons.star_rounded,
          label: '$xp XP',
          tooltip: '$xp total XP',
        ),
      ],
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.backgroundColor,
    required this.borderColor,
    required this.foregroundColor,
    required this.icon,
    required this.label,
    required this.tooltip,
  });

  final Color backgroundColor;
  final Color borderColor;
  final Color foregroundColor;
  final IconData icon;
  final String label;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: foregroundColor),
            const SizedBox(width: 4),
            Text(
              label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: foregroundColor,
                    fontWeight: FontWeight.w800,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
