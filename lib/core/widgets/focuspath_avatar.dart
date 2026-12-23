import 'package:material_ui/material_ui.dart';

import '../theme/focuspath_colors.dart';

class AvatarChoice {
  const AvatarChoice({
    required this.key,
    required this.label,
    required this.icon,
  });

  final String key;
  final String label;
  final IconData icon;
}

/// Maps profile avatar keys (and legacy web emoji strings from Supabase profiles)
/// into FocusPath's cohesive minimal vector icon set—zero raw emojis rendered.
class FocusPathAvatar extends StatelessWidget {
  const FocusPathAvatar({
    super.key,
    required this.avatarKey,
    this.size = 56,
  });

  final String avatarKey;
  final double size;

  static const List<AvatarChoice> choices = [
    AvatarChoice(key: 'compass', label: 'Compass', icon: Icons.explore_rounded),
    AvatarChoice(key: 'sprout', label: 'Sprout', icon: Icons.eco_rounded),
    AvatarChoice(key: 'target', label: 'Target', icon: Icons.track_changes_rounded),
    AvatarChoice(key: 'star', label: 'Star', icon: Icons.star_rounded),
    AvatarChoice(key: 'bolt', label: 'Energy', icon: Icons.bolt_rounded),
    AvatarChoice(key: 'shield', label: 'Shield', icon: Icons.shield_rounded),
    AvatarChoice(key: 'mountain', label: 'Summit', icon: Icons.landscape_rounded),
    AvatarChoice(key: 'book', label: 'Learner', icon: Icons.menu_book_rounded),
    AvatarChoice(key: 'flame', label: 'Streak', icon: Icons.local_fire_department_rounded),
    AvatarChoice(key: 'spa', label: 'Calm', icon: Icons.spa_rounded),
  ];

  static IconData resolveIcon(String rawKey) {
    final normalized = rawKey.trim().toLowerCase();
    for (final choice in choices) {
      if (choice.key == normalized) return choice.icon;
    }
    return switch (rawKey.trim()) {
      '🌱' || '🌿' || '🌻' => Icons.eco_rounded,
      '⭐' => Icons.star_rounded,
      '🧭' => Icons.explore_rounded,
      '🎯' => Icons.track_changes_rounded,
      '🦊' || '🦉' || '🐼' || '🐯' || '🐻' || '🐸' || '🐰' || '🐱' || '🐶' || '🦋' || '🐧' =>
        Icons.auto_awesome_rounded,
      _ => Icons.person_rounded,
    };
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            FocusPathColors.weekDotActiveBg,
            FocusPathColors.highlightAmberRing,
          ],
        ),
        border: Border.all(color: Colors.white, width: 2.5),
        boxShadow: const [
          BoxShadow(
            color: FocusPathColors.borderLine,
            spreadRadius: 1.5,
            blurRadius: 0,
          ),
        ],
      ),
      alignment: Alignment.center,
      child: Icon(
        resolveIcon(avatarKey),
        size: size * 0.48,
        color: FocusPathColors.deepForestGreen,
      ),
    );
  }
}
