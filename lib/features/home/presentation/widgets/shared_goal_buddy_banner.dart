import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/focuspath_colors.dart';
import '../../../../core/widgets/focus_mascot_widget.dart';
import '../../../../core/widgets/focuspath_avatar.dart';
import '../../../../core/widgets/focuspath_components.dart';
import '../../../state/domain/app_state_model.dart';

/// Compact, cheerful Buddy Banner rendered on HomeScreen **ONLY** when an active
/// Shared Goal with a Study Partner is currently selected/active.
///
/// Features both friends' avatars (custom-built vector or preset) posing side-by-side
/// with the chibi dragonfly mascot hovering/cheering between them.
class SharedGoalBuddyBanner extends StatelessWidget {
  const SharedGoalBuddyBanner({
    super.key,
    required this.goal,
    required this.userProfile,
    this.onTap,
  });

  final GoalSummary goal;
  final UserProfileState userProfile;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final fp = context.fp;
    final theme = Theme.of(context);
    final partner = goal.sharedWith;
    final partnerName = (partner?.name.trim().isNotEmpty == true)
        ? partner!.name.trim()
        : ((partner?.username.trim().isNotEmpty == true)
            ? '@${partner!.username.trim()}'
            : 'Study Buddy');
    final partnerAvatarKey = partner?.avatar ?? '🦉';

    return RepaintBoundary(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: fp.isDark
                    ? const [Color(0xFF193226), Color(0xFF213626)]
                    : const [Color(0xFFE7F7E4), Color(0xFFFFF8E1)],
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: fp.isDark
                    ? FocusPathColors.darkHeroBorder
                    : FocusPathColors.heroBorder,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    // Side-by-side buddy avatars with chibi dragonfly cheering between them
                    SizedBox(
                      width: 122,
                      height: 58,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Positioned(
                            left: 0,
                            bottom: 2,
                            child: Transform.rotate(
                              angle: -0.07,
                              child: FocusPathAvatar(
                                avatarKey: userProfile.avatar,
                                customAvatar: userProfile.customAvatar,
                                size: 46,
                              ),
                            ),
                          ),
                          Positioned(
                            right: 0,
                            bottom: 2,
                            child: Transform.rotate(
                              angle: 0.07,
                              child: FocusPathAvatar(
                                avatarKey: partnerAvatarKey,
                                customAvatar: partner?.customAvatar,
                                size: 46,
                              ),
                            ),
                          ),
                          const Positioned(
                            top: 0,
                            child: FocusMascotWidget(
                              size: 46,
                              gesture: MascotGesture.highFiveCheer,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          FocusPathBadge(
                            label: 'STUDY BUDDIES',
                            icon: Icons.group_rounded,
                            backgroundColor: fp.isDark
                                ? const Color(0xFF1C3A38)
                                : FocusPathColors.sharedGoalBg,
                            foregroundColor: fp.isDark
                                ? const Color(0xFF80CBC4)
                                : FocusPathColors.sharedGoalFg,
                          ),
                          const SizedBox(height: 5),
                          Text(
                            goal.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w900,
                              color: fp.ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'With $partnerName',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontSize: 12,
                              color: fp.mutedInk,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    FocusPathBadge(
                      label: '${goal.partnerStreak}d partner streak',
                      icon: Icons.local_fire_department_rounded,
                      backgroundColor: fp.streakBg,
                      foregroundColor: fp.streakFg,
                    ),
                    FocusPathBadge(
                      label: '${goal.sharedWeeklyXp} shared XP',
                      icon: Icons.star_rounded,
                      backgroundColor: fp.xpBg,
                      foregroundColor: fp.xpFg,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
