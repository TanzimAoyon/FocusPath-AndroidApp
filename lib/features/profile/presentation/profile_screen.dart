import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/services/app_settings_controller.dart';
import '../../../core/theme/focuspath_colors.dart';
import '../../../core/widgets/custom_avatar_model.dart';
import '../../../core/widgets/focuspath_avatar.dart';
import '../../../core/widgets/focuspath_components.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../settings/presentation/settings_screen.dart';
import '../../state/domain/app_state_model.dart';
import '../domain/progression_badges.dart';
import 'widgets/activity_bar_chart.dart';
import 'widgets/profile_trophy_shelf.dart';

/// Interactive Profile & Progression screen mirroring `#view-profile`
/// in `Frontend/index.html` and `renderProfile()` in `Frontend/app.js`.
///
/// Mentor Mode and skill pickers are intentionally excluded.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _editingProfile = false;
  bool _monthPeriod = false;
  final _handleController = TextEditingController();
  final _bioController = TextEditingController();
  String _selectedAvatar = '🦊';
  CustomAvatarConfig? _selectedCustomAvatar;
  int _selectedTargetMinutes = 25;

  @override
  void dispose() {
    _handleController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  void _startEditing(FocusPathAppState appState) {
    _handleController.text = appState.profile.handle;
    _bioController.text = appState.profile.bio;
    _selectedAvatar = appState.profile.avatar;
    _selectedCustomAvatar = appState.profile.customAvatar;
    _selectedTargetMinutes = appState.minutesTarget;
    setState(() => _editingProfile = true);
  }

  Future<void> _saveProfile() async {
    await ref.read(authControllerProvider.notifier).updateProfile(
          handle: _handleController.text,
          bio: _bioController.text,
          avatar: _selectedAvatar,
          customAvatar: _selectedCustomAvatar,
          clearCustomAvatar: _selectedCustomAvatar == null,
          minutesTarget: _selectedTargetMinutes,
        );
    if (!mounted) return;
    setState(() => _editingProfile = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Profile saved.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(authControllerProvider);
    final settings = ref.watch(appSettingsProvider);
    final appState = session.appState;
    final profile = appState.profile;
    final theme = Theme.of(context);
    final fp = context.fp;

    final trophyReport = ProgressionBadgeEvaluator.evaluate(appState);
    final pinnedId = (appState.extraFields['pinnedBadgeId']?.toString() ??
            settings.pinnedBadgeId)
        ?.trim();
    final pinnedBadge = trophyReport.badgeById(pinnedId);

    final displayName = profile.name.isNotEmpty
        ? profile.name
        : (session.account?.name ?? 'FocusPath Learner');

    final daysCount = _monthPeriod ? 30 : 7;
    final now = DateTime.now();
    const weekdayShort = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final activityLabels = <String>[];
    final activityValues = <int>[];
    for (var i = daysCount - 1; i >= 0; i--) {
      final d = DateTime(now.year, now.month, now.day)
          .subtract(Duration(days: i));
      final key = FocusPathAppState.formatDateKey(d);
      if (_monthPeriod) {
        activityLabels.add(i % 5 == 0 ? '${d.day}' : '');
      } else {
        activityLabels.add(weekdayShort[d.weekday - 1]);
      }
      final count = appState.history
          .where((entry) => entry['date']?.toString() == key)
          .length;
      activityValues.add(count);
    }

    final hourLabels = List<String>.generate(
      24,
      (h) => h % 4 == 0 ? '$h:00' : '',
    );
    final hourValues = List<int>.generate(
      24,
      (h) => appState.focusByHour['$h'] ?? 0,
    );

    final totalTimedByHour =
        appState.focusByHour.values.fold<int>(0, (a, b) => a + b);

    return RefreshIndicator(
      color: FocusPathColors.primaryGreen,
      onRefresh: () =>
          ref.read(authControllerProvider.notifier).refreshRemoteState(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          const FocusPathHeroBanner(
            eyebrow: 'Your progress profile',
            title: 'Progress you can actually see.',
            description:
                'Review your XP, streak, completed tasks, focus sessions, and daily patterns. Update your username so study partners can find you.',
            icon: Icons.bar_chart_rounded,
          ),
          const SizedBox(height: 16),
          FocusPathCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    FocusPathAvatar(
                      avatarKey:
                          _editingProfile ? _selectedAvatar : profile.avatar,
                      customAvatar: _editingProfile
                          ? _selectedCustomAvatar
                          : profile.customAvatar,
                      size: 68,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            displayName,
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          if (profile.handle.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              '@${profile.handle}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: fp.accentGreen,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                          if (pinnedBadge != null && pinnedBadge.isUnlocked) ...[
                            const SizedBox(height: 6),
                            Builder(
                              builder: (ctx) {
                                final (bg, _, fg) =
                                    ProfileTrophyShelf.tierPalette(
                                  pinnedBadge.tier,
                                  isDark: fp.isDark,
                                );
                                return FocusPathBadge(
                                  label:
                                      '${pinnedBadge.title} · ${pinnedBadge.tier.label}',
                                  icon: pinnedBadge.icon,
                                  backgroundColor: bg,
                                  foregroundColor: fg,
                                );
                              },
                            ),
                          ],
                          if (profile.bio.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              profile.bio,
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (!_editingProfile)
                  FocusPathButton(
                    label: 'Edit profile',
                    icon: Icons.edit_outlined,
                    variant: FocusPathButtonVariant.secondary,
                    compact: true,
                    onPressed: () => _startEditing(appState),
                  )
                else ...[
                  const Divider(height: 24),
                  TextField(
                    controller: _handleController,
                    maxLength: 40,
                    decoration: const InputDecoration(
                      labelText: 'Username (searchable by Study Partners)',
                      prefixIcon: Icon(Icons.alternate_email_rounded),
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _bioController,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Bio',
                      hintText: 'What are you focusing on right now?',
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    isExpanded: true,
                    initialValue: const [10, 15, 25, 40, 50, 60]
                            .contains(_selectedTargetMinutes)
                        ? _selectedTargetMinutes
                        : 25,
                    decoration: const InputDecoration(
                      labelText: 'Daily focus target',
                    ),
                    items: const [10, 15, 25, 40, 50, 60]
                        .map(
                          (m) => DropdownMenuItem<int>(
                            value: m,
                            child: Text('$m minutes'),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _selectedTargetMinutes = value);
                      }
                    },
                  ),
                  const SizedBox(height: 14),
                  FocusPathAvatarPicker(
                    selectedAvatar: _selectedAvatar,
                    customAvatar: _selectedCustomAvatar,
                    onSelected: (value) => setState(() {
                      _selectedAvatar = value;
                      _selectedCustomAvatar = null;
                    }),
                    onCustomAvatarChanged: (config) =>
                        setState(() => _selectedCustomAvatar = config),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FocusPathButton(
                        label: 'Save profile',
                        icon: Icons.check_rounded,
                        compact: true,
                        onPressed: _saveProfile,
                      ),
                      FocusPathButton(
                        label: 'Cancel',
                        variant: FocusPathButtonVariant.ghost,
                        compact: true,
                        onPressed: () =>
                            setState(() => _editingProfile = false),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 1.55,
            children: [
              _ProfileMetricBox(
                icon: Icons.star_rounded,
                iconColor: FocusPathColors.webDeepGreen,
                value: '${appState.xp}',
                label: 'Total XP',
              ),
              _ProfileMetricBox(
                icon: Icons.local_fire_department_rounded,
                iconColor: FocusPathColors.streakForeground,
                value: '${appState.streak}',
                label: 'Current streak',
              ),
              _ProfileMetricBox(
                icon: Icons.task_alt_rounded,
                iconColor: FocusPathColors.webDeepGreen,
                value: '${appState.completedTodoCount}',
                label: 'Tasks completed',
              ),
              _ProfileMetricBox(
                icon: Icons.timer_outlined,
                iconColor: fp.accentGreen,
                value: '${appState.totalCompletedSessions}',
                label: 'Sessions completed',
              ),
            ],
          ),
          const SizedBox(height: 16),
          ProfileTrophyShelf(
            report: trophyReport,
            pinnedBadgeId: pinnedBadge?.isUnlocked == true ? pinnedBadge!.id : null,
            onPinBadge: (badgeId) async {
              await ref
                  .read(authControllerProvider.notifier)
                  .setPinnedBadge(badgeId);
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    badgeId == null
                        ? 'Badge unpinned from profile.'
                        : 'Badge pinned to your profile!',
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _PeriodChip(
                label: 'This week',
                selected: !_monthPeriod,
                onTap: () => setState(() => _monthPeriod = false),
              ),
              const SizedBox(width: 8),
              _PeriodChip(
                label: 'This month',
                selected: _monthPeriod,
                onTap: () => setState(() => _monthPeriod = true),
              ),
            ],
          ),
          const SizedBox(height: 12),
          FocusPathCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Daily activity',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Completed tasks, roadmap stages, and focus sessions',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 14),
                ActivityBarChart(
                  labels: activityLabels,
                  values: activityValues,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          FocusPathCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'When you’re most active',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Timed focus sessions grouped by start hour',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 14),
                ActivityBarChart(
                  labels: hourLabels,
                  values: hourValues,
                  height: 155,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          FocusPathCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Focus quality',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                  childAspectRatio: 2.3,
                  children: [
                    _QualityStat(
                      value: '${appState.pauseCount}',
                      label: 'Pauses recorded',
                    ),
                    _QualityStat(
                      value: '${appState.totalCompletedMinutes}m',
                      label: 'Completed minutes',
                    ),
                    _QualityStat(
                      value: '$totalTimedByHour',
                      label: 'Timed sessions',
                    ),
                    _QualityStat(
                      value: '${appState.minutesTarget}m',
                      label: 'Daily target',
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          FocusPathCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Completed history',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                if (appState.history.isEmpty)
                  const FocusPathEmptyState(
                    icon: Icons.history_rounded,
                    title: 'No completed activity yet',
                    subtitle:
                        'Completed roadmap stages, tasks, and focus sessions will appear here.',
                  )
                else
                  for (final entry in appState.history.take(15))
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: fp.subtleSurface,
                        border: const Border(
                          left: BorderSide(
                            color: FocusPathColors.logAccent,
                            width: 3,
                          ),
                        ),
                        borderRadius: const BorderRadius.only(
                          topRight: Radius.circular(10),
                          bottomRight: Radius.circular(10),
                        ),
                      ),
                      child: Text(
                        '${entry['date'] ?? ''} ${entry['time'] ?? ''} · '
                        '${entry['type'] ?? 'activity'}: ${entry['title'] ?? ''} · '
                        '${entry['minutes'] ?? 0} min · +${entry['xp'] ?? 0} XP',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: fp.ink,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          FocusPathCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.shield_outlined,
                      size: 20,
                      color: FocusPathColors.webDeepGreen,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Account & Android Controls',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _AccountFieldBox(
                        label: 'Account',
                        value: displayName,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _AccountFieldBox(
                        label: session.isGuest ? 'Mode' : 'Email',
                        value: session.isGuest
                            ? 'Local Guest Mode'
                            : (session.account?.email ?? ''),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    FocusPathButton(
                      label: 'Theme & reminders',
                      icon: Icons.tune_rounded,
                      variant: FocusPathButtonVariant.secondary,
                      compact: true,
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const SettingsScreen(),
                        ),
                      ),
                    ),
                    FocusPathButton(
                      label: 'Enable notifications',
                      icon: Icons.notifications_active_outlined,
                      variant: FocusPathButtonVariant.secondary,
                      compact: true,
                      onPressed: () async {
                        final granted = await ref
                            .read(notificationServiceProvider)
                            .requestAndroidPermissions();
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              granted
                                  ? 'Android notifications enabled for FocusPath.'
                                  : 'Notifications can be enabled in Android settings.',
                            ),
                          ),
                        );
                      },
                    ),
                    FocusPathButton(
                      label:
                          session.isGuest ? 'Exit Guest Mode' : 'Sign out',
                      icon: Icons.logout_rounded,
                      variant: FocusPathButtonVariant.ghost,
                      compact: true,
                      onPressed: session.isBusy
                          ? null
                          : () => ref
                              .read(authControllerProvider.notifier)
                              .signOut(),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileMetricBox extends StatelessWidget {
  const _ProfileMetricBox({
    required this.icon,
    required this.iconColor,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final Color iconColor;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fp = context.fp;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: fp.subtleSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: fp.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: iconColor),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w900,
                    fontSize: 22,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(fontSize: 11.5),
          ),
        ],
      ),
    );
  }
}

class _PeriodChip extends StatelessWidget {
  const _PeriodChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fp = context.fp;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? fp.paleSage : fp.card,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? FocusPathColors.freshLeafGreen : fp.border,
          ),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: fp.accentGreen,
                fontWeight: FontWeight.w800,
              ),
        ),
      ),
    );
  }
}

class _QualityStat extends StatelessWidget {
  const _QualityStat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fp = context.fp;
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
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w900,
            ),
          ),
          Text(
            label,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _AccountFieldBox extends StatelessWidget {
  const _AccountFieldBox({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fp = context.fp;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: fp.readonlySurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: fp.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: theme.textTheme.labelSmall?.copyWith(
              fontSize: 10,
              color: fp.subtleMuted,
              letterSpacing: 0.7,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value.isNotEmpty ? value : '—',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: fp.ink,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
