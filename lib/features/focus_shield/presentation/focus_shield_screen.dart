import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/focuspath_colors.dart';
import '../../../core/theme/focuspath_theme.dart';
import '../../../core/widgets/focuspath_components.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../roadmap/domain/roadmap_stage.dart';

/// Full-screen distraction-free Focus Shield countdown route (`#1E3524` dark canvas)
/// mirroring `#focusOverlay` in `Frontend/index.html` + native Android hooks:
/// - `NotificationService.scheduleFocusTimerCompletion`
/// - `FocusShieldLockService` (`wakelock_plus` + Android `startLockTask()`/`stopLockTask()`)
class FocusShieldScreen extends ConsumerStatefulWidget {
  const FocusShieldScreen({
    super.key,
    required this.taskTitle,
    required this.durationMinutes,
    this.strictLockEnabled = false,
    this.linkedItemId,
    this.linkedItemType,
  });

  final String taskTitle;
  final int durationMinutes;
  final bool strictLockEnabled;
  final String? linkedItemId;
  final String? linkedItemType;

  @override
  ConsumerState<FocusShieldScreen> createState() => _FocusShieldScreenState();
}

class _FocusShieldScreenState extends ConsumerState<FocusShieldScreen> {
  Timer? _timer;
  late int _remainingSeconds;
  late final int _initialSeconds;
  bool _isPaused = false;
  bool _isBreakMode = false;
  bool _interrupted = false;
  bool _strictLockActive = false;
  bool _finishing = false;

  @override
  void initState() {
    super.initState();
    _initialSeconds = (widget.durationMinutes.clamp(1, 180)) * 60;
    _remainingSeconds = _initialSeconds;
    _startSession();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _cleanupNativeHooks();
    super.dispose();
  }

  Future<void> _cleanupNativeHooks() async {
    await ref.read(notificationServiceProvider).cancelFocusTimerNotification();
    if (_strictLockActive) {
      await ref.read(focusShieldLockServiceProvider).stopStrictScreenLock();
    } else {
      await ref.read(focusShieldLockServiceProvider).disableWakelock();
    }
  }

  Future<void> _startSession() async {
    final lockService = ref.read(focusShieldLockServiceProvider);
    if (widget.strictLockEnabled) {
      final started = await lockService.startStrictScreenLock();
      if (mounted) {
        setState(() => _strictLockActive = started);
      }
    } else {
      await lockService.enableWakelock();
    }

    await ref.read(notificationServiceProvider).scheduleFocusTimerCompletion(
          remaining: Duration(seconds: _remainingSeconds),
          taskTitle: widget.taskTitle,
        );

    _startTicker();
  }

  void _startTicker() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_remainingSeconds <= 1) {
        timer.cancel();
        setState(() => _remainingSeconds = 0);
        if (_isBreakMode) {
          _finishBreak();
        } else {
          _finishFocusSession();
        }
      } else {
        setState(() => _remainingSeconds--);
      }
    });
  }

  Future<void> _togglePause() async {
    if (_isBreakMode) return;

    if (_isPaused) {
      setState(() => _isPaused = false);
      await ref.read(notificationServiceProvider).scheduleFocusTimerCompletion(
            remaining: Duration(seconds: _remainingSeconds),
            taskTitle: widget.taskTitle,
          );
      _startTicker();
    } else {
      _timer?.cancel();
      setState(() {
        _isPaused = true;
        _interrupted = true;
      });
      await ref
          .read(notificationServiceProvider)
          .cancelFocusTimerNotification();
      await ref.read(authControllerProvider.notifier).recordFocusPause();
    }
  }

  Future<void> _startBreak() async {
    _timer?.cancel();
    await ref.read(notificationServiceProvider).cancelFocusTimerNotification();
    setState(() {
      _isBreakMode = true;
      _isPaused = false;
      _interrupted = true;
      _remainingSeconds = 5 * 60;
    });
    _startTicker();
  }

  void _finishBreak() {
    if (!mounted) return;
    setState(() {
      _isBreakMode = false;
      _isPaused = true;
      _remainingSeconds = _initialSeconds;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Break complete — resume your focus block when ready.'),
      ),
    );
  }

  Future<void> _finishFocusSession() async {
    if (_finishing) return;
    _finishing = true;
    await _cleanupNativeHooks();

    final feedback =
        await ref.read(authControllerProvider.notifier).completeFocusSession(
              title: widget.taskTitle,
              durationMinutes: widget.durationMinutes,
              interrupted: _interrupted,
              linkedItemId: widget.linkedItemId,
              linkedItemType: widget.linkedItemType,
            );

    if (!mounted) return;
    Navigator.of(context).pop(feedback);
  }

  Future<void> _endEarly() async {
    _timer?.cancel();
    await _cleanupNativeHooks();
    await ref.read(authControllerProvider.notifier).recordFocusPause();
    if (!mounted) return;
    Navigator.of(context).pop(null);
  }

  String _formatClock(int totalSeconds) {
    final mins = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: FocusPathTheme.focusShieldDark(useGoogleFonts: false),
      child: PopScope(
        canPop: !_strictLockActive,
        child: Scaffold(
          backgroundColor: FocusPathColors.focusShieldCanvas,
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: FocusPathColors.focusShieldSurface,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _strictLockActive
                                  ? Icons.lock_rounded
                                  : Icons.shield_outlined,
                              size: 15,
                              color: FocusPathColors.freshLeafGreen,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              _strictLockActive
                                  ? 'STRICT LOCK ACTIVE'
                                  : 'FOCUS SHIELD',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.5,
                                color: FocusPathColors.focusShieldMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      if (!_strictLockActive)
                        IconButton(
                          onPressed: _endEarly,
                          icon: const Icon(
                            Icons.close_rounded,
                            color: FocusPathColors.focusShieldMuted,
                          ),
                          tooltip: 'End session early',
                        ),
                    ],
                  ),
                  const Spacer(),
                  Text(
                    _isBreakMode ? 'SHORT BREAK' : 'ONE THING AT A TIME',
                    style: const TextStyle(
                      fontSize: 12,
                      letterSpacing: 2,
                      fontWeight: FontWeight.w800,
                      color: FocusPathColors.focusShieldMuted,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    widget.taskTitle,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 28),
                  Text(
                    _formatClock(_remainingSeconds),
                    style: const TextStyle(
                      fontSize: 72,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 3,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    _isBreakMode
                        ? 'Step away and rest. Return when the break timer ends.'
                        : _isPaused
                            ? 'Paused. Resume when you are ready.'
                            : 'Stay with this single block until the timer finishes.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 14,
                      color: FocusPathColors.focusShieldMuted,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 32),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    alignment: WrapAlignment.center,
                    children: [
                      if (!_isBreakMode)
                        FocusPathButton(
                          label: _isPaused ? 'Resume session' : 'Pause session',
                          icon: _isPaused
                              ? Icons.play_arrow_rounded
                              : Icons.pause_rounded,
                          onPressed: _togglePause,
                        ),
                      if (!_isBreakMode)
                        FocusPathButton(
                          label: 'Take a 5m break',
                          icon: Icons.coffee_outlined,
                          variant: FocusPathButtonVariant.secondary,
                          onPressed: _startBreak,
                        ),
                      FocusPathButton(
                        label: 'Complete now',
                        icon: Icons.check_circle_outline_rounded,
                        variant: FocusPathButtonVariant.secondary,
                        onPressed: _finishFocusSession,
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  TextButton.icon(
                    onPressed: _endEarly,
                    icon: const Icon(
                      Icons.stop_circle_outlined,
                      color: FocusPathColors.focusShieldMuted,
                      size: 18,
                    ),
                    label: Text(
                      _strictLockActive
                          ? 'Unlock & end session early (no XP)'
                          : 'End session early (no XP)',
                      style: const TextStyle(
                        color: FocusPathColors.focusShieldMuted,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    widget.strictLockEnabled
                        ? 'Screen wakelock and Android Lock Task Mode protect this focus block.'
                        : 'Screen wakelock and completion alarm are active for this session.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: FocusPathColors.focusShieldMuted
                          .withValues(alpha: 0.78),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Helper to launch Focus Shield and show XP / Stage Unlock feedback on return.
Future<void> launchFocusShield(
  BuildContext context, {
  required String taskTitle,
  required int durationMinutes,
  bool strictLockEnabled = false,
  String? linkedItemId,
  String? linkedItemType,
}) async {
  final result = await Navigator.of(context).push<CompletionFeedback?>(
    MaterialPageRoute<CompletionFeedback?>(
      fullscreenDialog: true,
      builder: (_) => FocusShieldScreen(
        taskTitle: taskTitle,
        durationMinutes: durationMinutes,
        strictLockEnabled: strictLockEnabled,
        linkedItemId: linkedItemId,
        linkedItemType: linkedItemType,
      ),
    ),
  );

  if (!context.mounted) return;
  if (result == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Session ended early. No XP awarded for unfinished block.'),
      ),
    );
    return;
  }

  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text('Focus session complete! +${result.xpEarned} XP earned.'),
    ),
  );

  if (result.unlockedStage != null) {
    await showStageUnlockedDialog(context, result.unlockedStage!);
  }
}

/// Reusable Stage Unlocked celebration dialog (clean vector trophy, zero emojis).
Future<void> showStageUnlockedDialog(
  BuildContext context,
  RoadmapStage stage,
) async {
  await showDialog<void>(
    context: context,
    builder: (dialogContext) {
      final theme = Theme.of(dialogContext);
      return Dialog(
        backgroundColor: FocusPathColors.cardSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: FocusPathColors.borderLine),
        ),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'ACHIEVEMENT UNLOCKED',
                style: theme.textTheme.labelSmall?.copyWith(
                  letterSpacing: 1.5,
                  color: FocusPathColors.webDeepGreen,
                ),
              ),
              const SizedBox(height: 14),
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: FocusPathColors.streakBackground,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: FocusPathColors.streakBorder,
                    width: 2,
                  ),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.emoji_events_rounded,
                  size: 34,
                  color: FocusPathColors.streakForeground,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Stage unlocked',
                style: theme.textTheme.headlineSmall,
              ),
              const SizedBox(height: 6),
              Text(
                stage.title,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: FocusPathColors.webDeepGreen,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                stage.description,
                style: theme.textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              FocusPathButton(
                label: 'OK, let’s go',
                icon: Icons.arrow_forward_rounded,
                expand: true,
                onPressed: () => Navigator.of(dialogContext).pop(),
              ),
            ],
          ),
        ),
      );
    },
  );
}
