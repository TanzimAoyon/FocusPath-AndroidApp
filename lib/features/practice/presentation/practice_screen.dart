import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/focuspath_colors.dart';
import '../../../core/widgets/focuspath_components.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../focus_shield/presentation/focus_shield_screen.dart';
import '../../state/domain/app_state_model.dart';

/// Full interactive Practice Studio screen mirroring `#view-practice`
/// in `Frontend/index.html` and `renderPractices()` in `Frontend/app.js`.
class PracticeScreen extends ConsumerStatefulWidget {
  const PracticeScreen({super.key});

  @override
  ConsumerState<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends ConsumerState<PracticeScreen> {
  final _titleController = TextEditingController();
  final _planController = TextEditingController();
  String _preset = '';
  String _date = FocusPathAppState.todayKey();
  String _time = '';
  int _duration = 25;
  String _cadence = 'daily';
  String? _selectedGoalId;
  bool _goalInitialized = false;
  bool _saving = false;
  String _filter = 'today';

  static const _durations = [10, 15, 25, 40, 50, 60, 90];
  static const _cadences = [
    ('daily', 'Daily'),
    ('weekdays', 'Weekdays'),
    ('3x_week', '3x / week'),
    ('weekly', 'Weekly'),
  ];
  static const _filters = [
    ('today', 'Today'),
    ('tomorrow', 'Tomorrow'),
    ('week', 'This week'),
    ('nextweek', 'Next week'),
    ('all', 'All'),
    ('successful', 'Successful sessions'),
  ];

  @override
  void dispose() {
    _titleController.dispose();
    _planController.dispose();
    super.dispose();
  }

  void _applyPreset(String value) {
    setState(() {
      _preset = value;
      if (value == 'high') {
        _titleController.text = 'High-priority skill practice';
        _planController.text =
            'Solve a demanding task without looking for the answer, then explain the result.';
        _duration = 50;
      } else if (value == 'medium') {
        _titleController.text = 'Medium-priority guided practice';
        _planController.text =
            'Complete focused examples, identify mistakes, and repeat one example without help.';
        _duration = 25;
      } else if (value == 'low') {
        _titleController.text = 'Light review session';
        _planController.text =
            'Review notes, study a short example, and summarise what you understood.';
        _duration = 15;
      }
    });
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(_date) ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked == null) return;
    setState(() => _date = FocusPathAppState.formatDateKey(picked));
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
    if (picked == null) return;
    setState(() {
      _time =
          '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    });
  }

  Future<void> _createPractice() async {
    if (_saving) return;
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Name your practice session first.')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      await ref.read(authControllerProvider.notifier).createPractice(
            title: title,
            priority: _preset.isNotEmpty ? _preset : 'medium',
            date: _date,
            time: _time,
            duration: _duration,
            cadence: _cadence,
            plan: _planController.text.trim(),
            goalId: _selectedGoalId,
          );
      if (!mounted) return;
      _titleController.clear();
      _planController.clear();
      setState(() {
        _preset = '';
        _time = '';
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Practice session saved.')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _togglePractice(Map<String, dynamic> item, bool done) async {
    final id = (item['id'] ?? '').toString();
    final feedback = await ref
        .read(authControllerProvider.notifier)
        .togglePractice(id, done);
    if (!mounted) return;
    if (done && feedback != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            feedback.xpEarned > 0
                ? 'Practice complete! +${feedback.xpEarned} XP earned.'
                : 'Practice marked completed.',
          ),
        ),
      );
      if (feedback.unlockedStage != null) {
        await showStageUnlockedDialog(context, feedback.unlockedStage!);
      }
    }
  }

  Future<void> _editPractice(
    Map<String, dynamic> item,
    List<GoalSummary> goals,
  ) async {
    final titleCtrl = TextEditingController(
      text: (item['title'] ?? '').toString(),
    );
    final planCtrl = TextEditingController(
      text: (item['plan'] ?? '').toString(),
    );
    var priority = (item['priority'] ?? 'medium').toString();
    if (!const ['high', 'medium', 'low'].contains(priority)) {
      priority = 'medium';
    }
    var date = (item['date'] ?? FocusPathAppState.todayKey()).toString();
    var time = (item['time'] ?? '').toString();
    var duration = (item['duration'] as num?)?.toInt() ?? 25;
    if (!_durations.contains(duration)) duration = 25;
    var cadence = (item['cadence'] ?? 'daily').toString();
    if (!_cadences.any((c) => c.$1 == cadence)) cadence = 'daily';
    String? goalId = item['goalId']?.toString();
    if (goalId != null && !goals.any((g) => g.id == goalId)) goalId = null;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (sheetCtx, setSheetState) {
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.of(sheetCtx).viewInsets.bottom,
                ),
                child: Container(
                  decoration: const BoxDecoration(
                    color: FocusPathColors.cardSurface,
                    borderRadius:
                        BorderRadius.vertical(top: Radius.circular(24)),
                  ),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Edit practice session',
                                style: Theme.of(sheetCtx)
                                    .textTheme
                                    .titleLarge
                                    ?.copyWith(fontWeight: FontWeight.w900),
                              ),
                            ),
                            IconButton(
                              onPressed: () =>
                                  Navigator.of(sheetCtx).pop(false),
                              icon: const Icon(Icons.close_rounded),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: titleCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Session name',
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: DropdownButtonFormField<int>(
                                isExpanded: true,
                                initialValue: duration,
                                decoration: const InputDecoration(
                                  labelText: 'Duration',
                                ),
                                items: _durations
                                    .map(
                                      (m) => DropdownMenuItem(
                                        value: m,
                                        child: Text('$m min'),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (v) {
                                  if (v != null) {
                                    setSheetState(() => duration = v);
                                  }
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                isExpanded: true,
                                initialValue: cadence,
                                decoration: const InputDecoration(
                                  labelText: 'Cadence',
                                ),
                                items: _cadences
                                    .map(
                                      (c) => DropdownMenuItem(
                                        value: c.$1,
                                        child: Text(c.$2),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (v) {
                                  if (v != null) {
                                    setSheetState(() => cadence = v);
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: InkWell(
                                onTap: () async {
                                  final picked = await showDatePicker(
                                    context: sheetCtx,
                                    initialDate: DateTime.tryParse(date) ??
                                        DateTime.now(),
                                    firstDate: DateTime(2020),
                                    lastDate: DateTime(2035),
                                  );
                                  if (picked != null) {
                                    setSheetState(
                                      () => date =
                                          FocusPathAppState.formatDateKey(
                                        picked,
                                      ),
                                    );
                                  }
                                },
                                child: InputDecorator(
                                  decoration: const InputDecoration(
                                    labelText: 'Date',
                                  ),
                                  child: Text(date),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: InkWell(
                                onTap: () async {
                                  final picked = await showTimePicker(
                                    context: sheetCtx,
                                    initialTime: TimeOfDay.now(),
                                  );
                                  if (picked != null) {
                                    setSheetState(() {
                                      time =
                                          '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
                                    });
                                  }
                                },
                                child: InputDecorator(
                                  decoration: const InputDecoration(
                                    labelText: 'Start time',
                                  ),
                                  child: Text(
                                    time.isNotEmpty ? time : 'Any time',
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: planCtrl,
                          maxLines: 3,
                          decoration: const InputDecoration(
                            labelText: 'Practice plan',
                          ),
                        ),
                        const SizedBox(height: 16),
                        FocusPathButton(
                          label: 'Save changes',
                          icon: Icons.check_rounded,
                          expand: true,
                          onPressed: () {
                            if (titleCtrl.text.trim().isEmpty) return;
                            Navigator.of(sheetCtx).pop(true);
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    if (saved == true && mounted) {
      await ref.read(authControllerProvider.notifier).updatePractice(
            id: (item['id'] ?? '').toString(),
            title: titleCtrl.text.trim(),
            priority: priority,
            date: date,
            time: time,
            duration: duration,
            cadence: cadence,
            plan: planCtrl.text.trim(),
            goalId: goalId,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Practice session updated.')),
        );
      }
    }

    titleCtrl.dispose();
    planCtrl.dispose();
  }

  bool _matchesFilter(Map<String, dynamic> item, String filter) {
    final done = item['done'] == true;
    if (filter == 'successful') return done;
    if (filter == 'all') return true;

    final today = FocusPathAppState.todayKey();
    final tomorrow = FocusPathAppState.plusDaysKey(1);
    final itemDate = (item['date'] ?? today).toString();
    if (filter == 'today') return itemDate == today;
    if (filter == 'tomorrow') return itemDate == tomorrow;

    final parsed =
        DateTime.tryParse('${itemDate}T12:00:00') ?? DateTime.now();
    final now = DateTime.now();
    final startOfWeek = DateTime(now.year, now.month, now.day)
        .subtract(Duration(days: now.weekday - 1));
    if (filter == 'week') {
      final end = startOfWeek.add(const Duration(days: 7));
      return !parsed.isBefore(startOfWeek) && parsed.isBefore(end);
    }
    if (filter == 'nextweek') {
      final nextStart = startOfWeek.add(const Duration(days: 7));
      final nextEnd = nextStart.add(const Duration(days: 7));
      return !parsed.isBefore(nextStart) && parsed.isBefore(nextEnd);
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(authControllerProvider);
    final appState = session.appState;
    final goals = appState.goals;
    final theme = Theme.of(context);

    if (!_goalInitialized) {
      _selectedGoalId = appState.activeGoal?.id;
      _goalInitialized = true;
    } else if (_selectedGoalId != null &&
        !goals.any((g) => g.id == _selectedGoalId)) {
      _selectedGoalId = null;
    }

    final filtered =
        appState.practices.where((p) => _matchesFilter(p, _filter)).toList();

    return RefreshIndicator(
      color: FocusPathColors.primaryGreen,
      onRefresh: () =>
          ref.read(authControllerProvider.notifier).refreshRemoteState(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          const FocusPathHeroBanner(
            eyebrow: 'Practice studio',
            title: 'Make practice a session, not a checkbox.',
            description:
                'Plan repeatable skill-building sessions, run a Focus Shield countdown, or mark sessions complete to earn +10 XP and advance your milestones.',
            icon: Icons.school_outlined,
          ),
          const SizedBox(height: 16),
          FocusPathCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.add_circle_outline_rounded,
                      size: 20,
                      color: FocusPathColors.webDeepGreen,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Create a practice session',
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: _preset,
                  decoration: const InputDecoration(
                    labelText: 'Preset by priority',
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: '',
                      child: Text('Custom / no preset'),
                    ),
                    DropdownMenuItem(
                      value: 'high',
                      child: Text('High — demanding practice (50 min)'),
                    ),
                    DropdownMenuItem(
                      value: 'medium',
                      child: Text('Medium — steady practice (25 min)'),
                    ),
                    DropdownMenuItem(
                      value: 'low',
                      child: Text('Low — light review (15 min)'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) _applyPreset(v);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _titleController,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Session name',
                    hintText: 'e.g. Dart async & state practice',
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: _pickDate,
                        borderRadius: BorderRadius.circular(14),
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            labelText: 'Schedule date',
                            suffixIcon:
                                Icon(Icons.calendar_today_outlined, size: 18),
                          ),
                          child: Text(_date),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: InkWell(
                        onTap: _pickTime,
                        borderRadius: BorderRadius.circular(14),
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            labelText: 'Start time',
                            suffixIcon: Icon(Icons.schedule_outlined, size: 18),
                          ),
                          child: Text(_time.isNotEmpty ? _time : 'Any time'),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        isExpanded: true,
                        initialValue: _duration,
                        decoration: const InputDecoration(labelText: 'Duration'),
                        items: _durations
                            .map(
                              (m) => DropdownMenuItem(
                                value: m,
                                child: Text('$m min'),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _duration = v);
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: _cadence,
                        decoration: const InputDecoration(labelText: 'Cadence'),
                        items: _cadences
                            .map(
                              (c) => DropdownMenuItem(
                                value: c.$1,
                                child: Text(c.$2),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _cadence = v);
                        },
                      ),
                    ),
                  ],
                ),
                if (goals.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String?>(
                    isExpanded: true,
                    initialValue: _selectedGoalId,
                    decoration: const InputDecoration(
                      labelText: 'Link to goal (optional)',
                    ),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('General practice (no linked goal)'),
                      ),
                      for (final goal in goals)
                        DropdownMenuItem<String?>(
                          value: goal.id,
                          child: Text(
                            goal.title,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (v) => setState(() => _selectedGoalId = v),
                  ),
                ],
                const SizedBox(height: 12),
                TextField(
                  controller: _planController,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'What will you do in this session?',
                    hintText:
                        'Write specific exercises, drills, or questions to work through…',
                  ),
                ),
                const SizedBox(height: 14),
                FocusPathButton(
                  label: 'Save practice session',
                  icon: Icons.add_rounded,
                  onPressed: _createPractice,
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
                      Icons.menu_book_outlined,
                      size: 20,
                      color: FocusPathColors.webDeepGreen,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Upcoming and past sessions',
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final entry in _filters)
                      InkWell(
                        onTap: () => setState(() => _filter = entry.$1),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: _filter == entry.$1
                                ? FocusPathColors.paleSage
                                : FocusPathColors.cardSurface,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: _filter == entry.$1
                                  ? FocusPathColors.freshLeafGreen
                                  : FocusPathColors.borderLine,
                            ),
                          ),
                          child: Text(
                            entry.$2,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: FocusPathColors.webDeepGreen,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                if (filtered.isEmpty)
                  const FocusPathEmptyState(
                    icon: Icons.school_outlined,
                    title: 'No practice sessions in this view',
                    subtitle:
                        'Create a practice session above or add AI milestone suggestions from the Goals tab.',
                  )
                else
                  for (final item in filtered)
                    _PracticeSessionCard(
                      item: item,
                      onToggle: (done) => _togglePractice(item, done),
                      onStart: () => launchFocusShield(
                        context,
                        taskTitle:
                            (item['title'] ?? 'Practice session').toString(),
                        durationMinutes:
                            (item['duration'] as num?)?.toInt() ?? 25,
                        linkedItemId: item['id']?.toString(),
                        linkedItemType: 'practice',
                      ),
                      onRemind: () async {
                        final res = await ref
                            .read(authControllerProvider.notifier)
                            .schedulePracticeReminder(
                              (item['id'] ?? '').toString(),
                            );
                        if (!context.mounted) return;
                        final message = !res.permissionGranted
                            ? 'Allow notification permission in Android settings for reminders.'
                            : res.scheduled
                                ? (res.usedExactAlarm
                                    ? 'Exact Android reminder scheduled.'
                                    : 'Practice reminder scheduled (inexact mode).')
                                : 'Could not schedule reminder on this device.';
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(message)),
                        );
                      },
                      onEdit: () => _editPractice(item, goals),
                      onDelete: () async {
                        await ref
                            .read(authControllerProvider.notifier)
                            .deletePractice((item['id'] ?? '').toString());
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Practice session deleted.'),
                          ),
                        );
                      },
                    ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PracticeSessionCard extends StatelessWidget {
  const _PracticeSessionCard({
    required this.item,
    required this.onToggle,
    required this.onStart,
    required this.onRemind,
    required this.onEdit,
    required this.onDelete,
  });

  final Map<String, dynamic> item;
  final ValueChanged<bool> onToggle;
  final VoidCallback onStart;
  final VoidCallback onRemind;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final done = item['done'] == true;
    final title = (item['title'] ?? 'Practice session').toString();
    final plan = (item['plan'] ?? '').toString().trim();
    final priority = (item['priority'] ?? 'medium').toString();
    final date = (item['date'] ?? '').toString();
    final time = (item['time'] ?? '').toString();
    final duration = (item['duration'] as num?)?.toInt() ?? 25;
    final cadence = (item['cadence'] ?? 'daily').toString();

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: done ? const Color(0xFFF5FAF1) : FocusPathColors.cardSurface,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: done
              ? FocusPathColors.milestoneBorder
              : FocusPathColors.borderLine,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InkWell(
                onTap: () => onToggle(!done),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  width: 24,
                  height: 24,
                  margin: const EdgeInsets.only(top: 1),
                  decoration: BoxDecoration(
                    color: done
                        ? FocusPathColors.freshLeafGreen
                        : FocusPathColors.cardSurface,
                    borderRadius: BorderRadius.circular(7),
                    border: Border.all(
                      color: done
                          ? FocusPathColors.freshLeafGreen
                          : const Color(0xFFC7D7C3),
                      width: 2,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: done
                      ? const Icon(
                          Icons.check_rounded,
                          size: 16,
                          color: Colors.white,
                        )
                      : null,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    decoration: done ? TextDecoration.lineThrough : null,
                    color: done
                        ? FocusPathColors.mutedInk
                        : FocusPathColors.ink,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (done)
                const FocusPathBadge(
                  label: 'Completed',
                  icon: Icons.check_rounded,
                )
              else
                FocusPathPriorityBadge(priority: priority),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              _PracticeMeta(
                icon: Icons.calendar_today_outlined,
                text: date.isNotEmpty ? date : 'Today',
              ),
              _PracticeMeta(
                icon: Icons.schedule_outlined,
                text: time.isNotEmpty ? time : 'Any time',
              ),
              _PracticeMeta(
                icon: Icons.timer_outlined,
                text: '$duration min',
              ),
              _PracticeMeta(
                icon: Icons.repeat_rounded,
                text: cadence,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            plan.isNotEmpty ? plan : 'No practice notes added.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (!done)
                FocusPathButton(
                  label: 'Start practice',
                  icon: Icons.play_arrow_rounded,
                  compact: true,
                  onPressed: onStart,
                ),
              if (!done)
                FocusPathButton(
                  label: 'Mark completed',
                  icon: Icons.check_rounded,
                  variant: FocusPathButtonVariant.secondary,
                  compact: true,
                  onPressed: () => onToggle(true),
                ),
              if (!done)
                FocusPathButton(
                  label: 'Set reminder',
                  icon: Icons.notifications_outlined,
                  variant: FocusPathButtonVariant.secondary,
                  compact: true,
                  onPressed: onRemind,
                ),
              FocusPathButton(
                label: 'Edit',
                icon: Icons.edit_outlined,
                variant: FocusPathButtonVariant.ghost,
                compact: true,
                onPressed: onEdit,
              ),
              FocusPathButton(
                label: 'Delete',
                icon: Icons.delete_outline_rounded,
                variant: FocusPathButtonVariant.ghost,
                compact: true,
                onPressed: onDelete,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PracticeMeta extends StatelessWidget {
  const _PracticeMeta({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: FocusPathColors.subtleMuted),
        const SizedBox(width: 4),
        Text(
          text,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 11.5),
        ),
      ],
    );
  }
}
