import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/services/app_settings_controller.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/theme/focuspath_colors.dart';
import '../../../core/widgets/focuspath_components.dart';
import '../../auth/presentation/auth_controller.dart';

/// App Settings screen providing:
/// 1. Appearance switcher (`Day`, `Dark`, `Device`) persisted across launches.
/// 2. Smart Daily Streak & Shared-Goal local notification controls (zero background drain).
/// 3. Android notification permission & account quick controls.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _pickReminderTime(
    BuildContext context,
    WidgetRef ref,
    AppSettingsState settings,
  ) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: settings.streakReminderTime,
    );
    if (picked == null) return;

    await ref
        .read(appSettingsProvider.notifier)
        .setStreakReminderTime(picked.hour, picked.minute);
    final res = await ref
        .read(authControllerProvider.notifier)
        .syncSmartDailyStreakReminder(requestPermission: true);

    if (!context.mounted) return;
    final formatted = ref.read(appSettingsProvider).formattedReminderTime;
    final msg = !res.permissionGranted
        ? 'Allow notifications in Android settings to receive streak reminders.'
        : 'Daily streak reminder set for $formatted.';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appSettingsProvider);
    final authState = ref.watch(authControllerProvider);
    final appState = authState.appState;
    final fp = context.fp;
    final theme = Theme.of(context);

    final authController = ref.read(authControllerProvider.notifier);
    final completedToday = authController.hasCompletedStreakActionToday;
    final activePartnerName = authController.activeSharedGoalPartnerName;
    final previewCopy = NotificationService.buildSmartStreakCopy(
      streak: appState.streak,
      activePartnerName: activePartnerName,
    );

    return Scaffold(
      backgroundColor: fp.canvas,
      appBar: AppBar(
        backgroundColor: fp.canvas,
        title: const Text('Settings'),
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
            eyebrow: 'Preferences',
            title: 'Make FocusPath yours.',
            description:
                'Choose your preferred appearance and configure calm, battery-friendly local streak reminders.',
            icon: Icons.tune_rounded,
          ),
          const SizedBox(height: 16),
          FocusPathCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.palette_outlined,
                      size: 20,
                      color: fp.accentGreen,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Appearance',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Switch between FocusPath’s warm Day palette, deep forest-slate Dark mode, or your Android system theme.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _ThemeOptionTile(
                        label: 'Day',
                        subtitle: 'Light',
                        icon: Icons.light_mode_outlined,
                        selected: settings.themeMode == ThemeMode.light,
                        onTap: () => ref
                            .read(appSettingsProvider.notifier)
                            .setThemeMode(ThemeMode.light),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _ThemeOptionTile(
                        label: 'Dark',
                        subtitle: 'Forest',
                        icon: Icons.dark_mode_outlined,
                        selected: settings.themeMode == ThemeMode.dark,
                        onTap: () => ref
                            .read(appSettingsProvider.notifier)
                            .setThemeMode(ThemeMode.dark),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _ThemeOptionTile(
                        label: 'Device',
                        subtitle: 'Auto',
                        icon: Icons.phone_android_outlined,
                        selected: settings.themeMode == ThemeMode.system,
                        onTap: () => ref
                            .read(appSettingsProvider.notifier)
                            .setThemeMode(ThemeMode.system),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          FocusPathCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.local_fire_department_outlined,
                      size: 20,
                      color: fp.streakFg,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Daily streak reminders',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Switch(
                      value: settings.streakReminderEnabled,
                      activeThumbColor: FocusPathColors.freshLeafGreen,
                      onChanged: (enabled) async {
                        await ref
                            .read(appSettingsProvider.notifier)
                            .setStreakReminderEnabled(enabled);
                        final res = await ref
                            .read(authControllerProvider.notifier)
                            .syncSmartDailyStreakReminder(
                              requestPermission: enabled,
                            );
                        if (!context.mounted) return;
                        final text = !enabled
                            ? 'Daily streak reminders paused.'
                            : (!res.permissionGranted
                                ? 'Enable notifications in Android settings for streak alerts.'
                                : 'Daily streak reminders active.');
                        ScaffoldMessenger.of(context)
                            .showSnackBar(SnackBar(content: Text(text)));
                      },
                    ),
                  ],
                ),
                Text(
                  'Only alerts you locally when you haven’t logged daily progress yet—cancels automatically once today’s streak is complete.',
                  style: theme.textTheme.bodySmall,
                ),
                if (settings.streakReminderEnabled) ...[
                  const SizedBox(height: 14),
                  InkWell(
                    onTap: () => _pickReminderTime(context, ref, settings),
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: fp.subtleSurface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: fp.border),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.schedule_rounded,
                            size: 18,
                            color: fp.accentGreen,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Reminder time',
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  completedToday
                                      ? 'Today is done · next check tomorrow at ${settings.formattedReminderTime}'
                                      : 'Scheduled for ${settings.formattedReminderTime} if not completed yet',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          FocusPathBadge(
                            label: settings.formattedReminderTime,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: fp.streakBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: fp.streakBorder),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.notifications_active_outlined,
                          size: 18,
                          color: fp.streakFg,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'NEXT REMINDER MESSAGE',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  fontSize: 10,
                                  color: fp.streakFg,
                                  letterSpacing: 1.1,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                previewCopy,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: fp.ink,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          FocusPathCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.volume_up_outlined,
                      size: 20,
                      color: fp.accentGreen,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Notifications & Sounds',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Switch(
                      value: settings.soundEffectsEnabled,
                      activeThumbColor: FocusPathColors.primaryGreen,
                      onChanged: (enabled) => ref
                          .read(appSettingsProvider.notifier)
                          .setSoundEffectsEnabled(enabled),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Play crisp in-app chimes when you complete a To-Do, Practice session, or natural 00:00 Focus Shield block.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FocusPathButton(
                      label: 'Test Completion Chime',
                      icon: Icons.music_note_rounded,
                      variant: FocusPathButtonVariant.secondary,
                      compact: true,
                      onPressed: () async {
                        await ref
                            .read(soundEffectsServiceProvider)
                            .playFocusComplete(enabled: true);
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Playing Focus Shield completion chime…'),
                          ),
                        );
                      },
                    ),
                    FocusPathButton(
                      label: 'Test Alarm Notification (5s)',
                      icon: Icons.alarm_on_rounded,
                      variant: FocusPathButtonVariant.secondary,
                      compact: true,
                      onPressed: () async {
                        final res = await ref
                            .read(notificationServiceProvider)
                            .scheduleTestAlarmInSeconds(seconds: 5);
                        if (!context.mounted) return;
                        final msg = !res.permissionGranted
                            ? 'Allow notification permission in Android settings first.'
                            : res.scheduled
                                ? 'Alarm scheduled in 5s — lock your screen now to verify!'
                                : 'Could not schedule test alarm on this device.';
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(msg)),
                        );
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          FocusPathCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.battery_saver_outlined,
                      size: 20,
                      color: fp.accentGreen,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Notifications not ringing?',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'On Xiaomi (MIUI/HyperOS), Samsung, or aggressive Android battery savers, set FocusPath battery usage to "Unrestricted" or "No restrictions" so scheduled Focus Shield alarms and task reminders fire reliably while the screen is off.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: fp.mutedInk,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FocusPathButton(
                      label: 'Battery settings',
                      icon: Icons.battery_charging_full_rounded,
                      variant: FocusPathButtonVariant.secondary,
                      compact: true,
                      onPressed: () async {
                        final opened = await ref
                            .read(notificationServiceProvider)
                            .openBatterySettings();
                        if (!opened && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Open Android Settings → Apps → FocusPath → Battery to allow unrestricted reminders.',
                              ),
                            ),
                          );
                        }
                      },
                    ),
                    FocusPathButton(
                      label: 'App info',
                      icon: Icons.settings_outlined,
                      variant: FocusPathButtonVariant.ghost,
                      compact: true,
                      onPressed: () async {
                        final opened = await ref
                            .read(notificationServiceProvider)
                            .openAppSettings();
                        if (!opened && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Open Android Settings → Apps → FocusPath to check Notifications & Autostart.',
                              ),
                            ),
                          );
                        }
                      },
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

class _ThemeOptionTile extends StatelessWidget {
  const _ThemeOptionTile({
    required this.label,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fp = context.fp;
    final theme = Theme.of(context);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
        decoration: BoxDecoration(
          color: selected ? fp.paleSage : fp.subtleSurface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? FocusPathColors.freshLeafGreen : fp.border,
            width: selected ? 1.8 : 1,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 22,
              color: selected ? fp.accentGreen : fp.mutedInk,
            ),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: selected ? fp.accentGreen : fp.ink,
              ),
            ),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}
