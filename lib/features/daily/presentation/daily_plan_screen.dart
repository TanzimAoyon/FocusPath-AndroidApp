import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/focuspath_colors.dart';
import '../../../core/widgets/focuspath_components.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../focus_shield/presentation/focus_shield_screen.dart';

/// Full interactive Daily Plan & Focus Shield setup screen mirroring `#view-daily`
/// in `Frontend/index.html` and `renderDaily()` in `Frontend/app.js`.
class DailyPlanScreen extends ConsumerStatefulWidget {
  const DailyPlanScreen({super.key});

  @override
  ConsumerState<DailyPlanScreen> createState() => _DailyPlanScreenState();
}

class _DailyPlanScreenState extends ConsumerState<DailyPlanScreen> {
  final _topTaskController = TextEditingController();
  late final TextEditingController _blockNoteController;
  bool _strictLockEnabled = false;

  static const _durations = [10, 15, 25, 40, 50];

  @override
  void initState() {
    super.initState();
    final daily = ref.read(authControllerProvider).appState.daily;
    _blockNoteController = TextEditingController(text: daily.blockNote);
  }

  @override
  void dispose() {
    _topTaskController.dispose();
    _blockNoteController.dispose();
    super.dispose();
  }

  Future<void> _addTopTask() async {
    final err = await ref
        .read(authControllerProvider.notifier)
        .addDailyTask(_topTaskController.text);
    if (!mounted) return;
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
      return;
    }
    _topTaskController.clear();
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(authControllerProvider);
    final appState = session.appState;
    final daily = appState.daily;
    final habits = appState.habits;
    final shield = appState.shield;
    final theme = Theme.of(context);

    final blockMinutes =
        _durations.contains(daily.blockTime) ? daily.blockTime : 25;
    final energyValue = const ['high', 'medium', 'low'].contains(daily.energy)
        ? daily.energy
        : 'medium';
    final soundValue = const ['silence', 'rain', 'classroom', 'forest']
            .contains(appState.sound)
        ? appState.sound
        : 'silence';

    return Scaffold(
      backgroundColor: FocusPathColors.creamBackground,
      appBar: AppBar(
        backgroundColor: FocusPathColors.creamBackground,
        title: const Text('Daily Plan'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          const FocusPathHeroBanner(
            eyebrow: 'Daily reset',
            title: 'Choose the three things that matter.',
            description:
                'Protect your attention by naming today’s top priorities, planning a focus block, and reducing distractions before you begin.',
            icon: Icons.wb_sunny_outlined,
          ),
          const SizedBox(height: 16),
          FocusPathCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.track_changes_rounded,
                      size: 20,
                      color: FocusPathColors.webDeepGreen,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'My top 3 tasks',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    FocusPathBadge(
                      label:
                          '${daily.completedCount}/${daily.tasks.length.clamp(0, 3)} complete',
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _topTaskController,
                        maxLength: 100,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _addTopTask(),
                        decoration: const InputDecoration(
                          hintText: 'Add one important task…',
                          counterText: '',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FocusPathButton(
                      label: 'Add',
                      icon: Icons.add_rounded,
                      variant: FocusPathButtonVariant.secondary,
                      onPressed: _addTopTask,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (daily.tasks.isEmpty)
                  Text(
                    'Choose up to three priorities for today.',
                    style: theme.textTheme.bodySmall,
                  )
                else
                  for (var i = 0; i < daily.tasks.length; i++)
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: const BoxDecoration(
                        border: Border(
                          bottom: BorderSide(color: Color(0xFFEEF2EB)),
                        ),
                      ),
                      child: Row(
                        children: [
                          _DailyCheckbox(
                            value: daily.tasks[i].done,
                            label: daily.tasks[i].text,
                            onChanged: (checked) => ref
                                .read(authControllerProvider.notifier)
                                .toggleDailyTask(i, checked),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: GestureDetector(
                              onTap: () => ref
                                  .read(authControllerProvider.notifier)
                                  .toggleDailyTask(i, !daily.tasks[i].done),
                              child: Text(
                                daily.tasks[i].text,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  decoration: daily.tasks[i].done
                                      ? TextDecoration.lineThrough
                                      : null,
                                  color: daily.tasks[i].done
                                      ? FocusPathColors.mutedInk
                                      : FocusPathColors.ink,
                                ),
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () => ref
                                .read(authControllerProvider.notifier)
                                .removeDailyTask(i),
                            icon: const Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: FocusPathColors.subtleMuted,
                            ),
                            tooltip: 'Remove task',
                            visualDensity: VisualDensity.compact,
                          ),
                        ],
                      ),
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
                    const Icon(
                      Icons.shield_outlined,
                      size: 20,
                      color: FocusPathColors.webDeepGreen,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Focus Shield Timer',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        isExpanded: true,
                        initialValue: blockMinutes,
                        decoration: const InputDecoration(
                          labelText: 'Countdown',
                        ),
                        items: _durations
                            .map(
                              (m) => DropdownMenuItem(
                                value: m,
                                child: Text('$m minutes'),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) {
                            ref
                                .read(authControllerProvider.notifier)
                                .updateDailySettings(blockTime: v);
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: energyValue,
                        decoration: const InputDecoration(
                          labelText: 'Energy',
                        ),
                        items: const [
                          DropdownMenuItem(value: 'high', child: Text('High')),
                          DropdownMenuItem(
                            value: 'medium',
                            child: Text('Medium'),
                          ),
                          DropdownMenuItem(value: 'low', child: Text('Low')),
                        ],
                        onChanged: (v) {
                          if (v != null) {
                            ref
                                .read(authControllerProvider.notifier)
                                .updateDailySettings(energy: v);
                          }
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _blockNoteController,
                  decoration: const InputDecoration(
                    labelText: 'Task for this focus block',
                    hintText: 'e.g. Practise one coding concept',
                  ),
                  onChanged: (v) => ref
                      .read(authControllerProvider.notifier)
                      .updateDailySettings(blockNote: v),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: soundValue,
                  decoration: const InputDecoration(labelText: 'Focus ambience'),
                  items: const [
                    DropdownMenuItem(value: 'silence', child: Text('Silence')),
                    DropdownMenuItem(value: 'rain', child: Text('Rain')),
                    DropdownMenuItem(
                      value: 'classroom',
                      child: Text('Classroom'),
                    ),
                    DropdownMenuItem(value: 'forest', child: Text('Forest')),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      ref
                          .read(authControllerProvider.notifier)
                          .updateDailySettings(sound: v);
                    }
                  },
                ),
                const SizedBox(height: 12),
                _DailyHabitRow(
                  value: _strictLockEnabled,
                  title: 'Enable Strict Lock Mode (Android App Pinning)',
                  subtitle:
                      'Pins FocusPath on screen with wakelock during the countdown so you stay focused.',
                  onChanged: (v) => setState(() => _strictLockEnabled = v),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Text(
                      '${blockMinutes.toString().padLeft(2, '0')}:00',
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: FocusPathButton(
                        label: 'Start focus timer',
                        icon: Icons.play_arrow_rounded,
                        expand: true,
                        onPressed: () {
                          final taskLabel =
                              _blockNoteController.text.trim().isNotEmpty
                                  ? _blockNoteController.text.trim()
                                  : 'One thing at a time.';
                          launchFocusShield(
                            context,
                            taskTitle: taskLabel,
                            durationMinutes: blockMinutes,
                            strictLockEnabled: _strictLockEnabled,
                          );
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  'Focus Shield readiness checklist',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                _DailyHabitRow(
                  value: shield['focusMode'] == true,
                  title: 'Android Focus mode enabled',
                  subtitle:
                      'Digital Wellbeing → Focus mode to pause distracting apps.',
                  onChanged: (v) => ref
                      .read(authControllerProvider.notifier)
                      .toggleShieldChecklist('focusMode', v),
                ),
                const SizedBox(height: 8),
                _DailyHabitRow(
                  value: shield['dnd'] == true,
                  title: 'Do Not Disturb enabled (optional)',
                  subtitle: 'Silence incoming alerts while in deep work.',
                  onChanged: (v) => ref
                      .read(authControllerProvider.notifier)
                      .toggleShieldChecklist('dnd', v),
                ),
                const SizedBox(height: 8),
                _DailyHabitRow(
                  value: shield['ready'] == true,
                  title: 'One task ready; distractions put away',
                  subtitle: 'Workspace clear and single outcome chosen.',
                  onChanged: (v) => ref
                      .read(authControllerProvider.notifier)
                      .toggleShieldChecklist('ready', v),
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
                    const Icon(
                      Icons.cleaning_services_outlined,
                      size: 20,
                      color: FocusPathColors.webDeepGreen,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Reduce distractions',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Text('Daily check-in', style: theme.textTheme.bodySmall),
                  ],
                ),
                const SizedBox(height: 12),
                _DailyHabitRow(
                  value: habits['social'] == true,
                  title: 'Limit social media',
                  subtitle: 'Decide in advance when you will check it.',
                  onChanged: (v) => ref
                      .read(authControllerProvider.notifier)
                      .toggleHabit('social', v),
                ),
                const SizedBox(height: 8),
                _DailyHabitRow(
                  value: habits['errands'] == true,
                  title: 'Group small errands',
                  subtitle: 'Cut unnecessary context switching.',
                  onChanged: (v) => ref
                      .read(authControllerProvider.notifier)
                      .toggleHabit('errands', v),
                ),
                const SizedBox(height: 8),
                _DailyHabitRow(
                  value: habits['sleep'] == true,
                  title: 'Protect sleep and recovery',
                  subtitle: 'Give tomorrow’s focus a stronger start.',
                  onChanged: (v) => ref
                      .read(authControllerProvider.notifier)
                      .toggleHabit('sleep', v),
                ),
                const SizedBox(height: 8),
                _DailyHabitRow(
                  value: habits['break'] == true,
                  title: 'Take a useful short break',
                  subtitle: 'Pause before your energy runs dry.',
                  onChanged: (v) => ref
                      .read(authControllerProvider.notifier)
                      .toggleHabit('break', v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const FocusPathQuoteCard(
            title: 'Before deep work',
            body:
                'Clear your workspace, choose one task, close unrelated apps, silence notifications, and decide when the block ends.',
          ),
        ],
      ),
    );
  }
}

class _DailyHabitRow extends StatelessWidget {
  const _DailyHabitRow({
    required this.value,
    required this.title,
    required this.subtitle,
    required this.onChanged,
  });

  final bool value;
  final String title;
  final String subtitle;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: () => onChanged(!value),
      borderRadius: BorderRadius.circular(13),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: value
              ? FocusPathColors.readonlySurface
              : FocusPathColors.cardSurface,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(
            color: value
                ? FocusPathColors.freshLeafGreen
                : FocusPathColors.borderLine,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _DailyCheckbox(
              value: value,
              label: title,
              onChanged: onChanged,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(subtitle, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DailyCheckbox extends StatelessWidget {
  const _DailyCheckbox({
    required this.value,
    required this.label,
    required this.onChanged,
  });

  final bool value;
  final String label;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      checked: value,
      label: label,
      child: InkWell(
        onTap: () => onChanged(!value),
        borderRadius: BorderRadius.circular(7),
        child: Container(
          width: 23,
          height: 23,
          margin: const EdgeInsets.only(top: 1),
          decoration: BoxDecoration(
            color: value
                ? FocusPathColors.freshLeafGreen
                : FocusPathColors.cardSurface,
            borderRadius: BorderRadius.circular(7),
            border: Border.all(
              color: value
                  ? FocusPathColors.freshLeafGreen
                  : const Color(0xFFC7D7C3),
              width: 2,
            ),
          ),
          alignment: Alignment.center,
          child: value
              ? const Icon(Icons.check_rounded, size: 15, color: Colors.white)
              : null,
        ),
      ),
    );
  }
}
