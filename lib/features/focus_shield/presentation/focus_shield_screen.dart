import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/services/ambient_audio_service.dart';
import '../../../core/services/app_settings_controller.dart';
import '../../../core/services/focus_shield_lock_service.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/services/sound_effects_service.dart';
import '../../../core/theme/focuspath_colors.dart';
import '../../../core/theme/focuspath_theme.dart';
import '../../../core/widgets/focus_celebration_sheet.dart';
import '../../../core/widgets/focuspath_components.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../coaching/domain/focus_coaching_engine.dart';
import '../../roadmap/domain/roadmap_stage.dart';

/// Full-screen distraction-free Focus Shield countdown route (`#1E3524` dark canvas)
/// mirroring `#focusOverlay` in `Frontend/index.html` + full Phase 3 Android integration:
/// - Wall-clock countdown (`_targetEndTime`) resilient to screen-off / Doze / backgrounding
/// - `NotificationService.scheduleFocusTimerCompletion` (exact alarm with graceful inexact fallback)
/// - `FocusShieldLockService` (`wakelock_plus` + Android `startLockTask()` / `stopLockTask()` / `isInLockTaskMode()`)
/// - Automatic manual-unpin detection with Re-pin action + 3-second hold-to-unlock emergency exit
class FocusShieldScreen extends ConsumerStatefulWidget {
  const FocusShieldScreen({
    super.key,
    required this.taskTitle,
    required this.durationMinutes,
    this.strictLockEnabled = false,
    this.linkedItemId,
    this.linkedItemType,
    this.nowProvider,
  });

  final String taskTitle;
  final int durationMinutes;
  final bool strictLockEnabled;
  final String? linkedItemId;
  final String? linkedItemType;
  final DateTime Function()? nowProvider;

  @override
  ConsumerState<FocusShieldScreen> createState() => _FocusShieldScreenState();
}

class _FocusShieldScreenState extends ConsumerState<FocusShieldScreen>
    with WidgetsBindingObserver {
  Timer? _timer;
  Timer? _lockPollTimer;
  Timer? _holdUnlockTimer;

  late final NotificationService _notificationService;
  late final FocusShieldLockService _lockService;
  late final AmbientAudioService _ambientAudio;
  late final SoundEffectsService _soundEffects;
  late final int _initialSeconds;
  late int _remainingSeconds;
  int? _savedFocusRemainingSeconds;
  DateTime? _targetEndTime;

  String _selectedSound = AmbientSoundCatalog.silenceId;
  double _ambientVolume = 0.65;
  bool _isPaused = false;
  bool _isBreakMode = false;
  int _activeBreakMinutes = 5;
  RefocusContext? _activeRefocusContext;
  bool _interrupted = false;
  bool _strictLockRequested = false;
  bool _strictLockActive = false;
  bool _confirmedPinEntered = false;
  bool _lockBrokenEarly = false;
  bool _finishing = false;
  bool _abandonDialogOpen = false;
  double _holdUnlockProgress = 0.0;
  NotificationScheduleResult? _alarmResult;

  DateTime _now() => (widget.nowProvider ?? DateTime.now)();

  static const int _emergencyHoldMillis = 3000;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _notificationService = ref.read(notificationServiceProvider);
    _lockService = ref.read(focusShieldLockServiceProvider);
    _ambientAudio = ref.read(ambientAudioServiceProvider);
    _soundEffects = ref.read(soundEffectsServiceProvider);
    _selectedSound = AmbientSoundCatalog.normalizeId(
      ref.read(authControllerProvider).appState.sound,
    );
    _ambientVolume = _ambientAudio.volume;
    _initialSeconds = (widget.durationMinutes.clamp(1, 180)) * 60;
    _remainingSeconds = _initialSeconds;
    _strictLockRequested = widget.strictLockEnabled;
    _startSession();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _lockPollTimer?.cancel();
    _holdUnlockTimer?.cancel();
    _cleanupNativeHooks();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_finishing) {
      _syncClockFromWallTime();
      _checkManualUnpin();
    }
  }

  Future<void> _cleanupNativeHooks() async {
    await _ambientAudio.stop(fade: false);
    await _notificationService.cancelFocusTimerNotification();
    if (_strictLockActive || _strictLockRequested) {
      await _lockService.stopStrictScreenLock();
    } else {
      await _lockService.disableWakelock();
    }
  }

  Future<void> _startSession() async {
    if (_strictLockRequested) {
      await _engageStrictLock();
    } else {
      await _lockService.enableWakelock();
    }

    if (_selectedSound != AmbientSoundCatalog.silenceId) {
      unawaited(
        _ambientAudio.playScene(_selectedSound, volume: _ambientVolume),
      );
    }

    _targetEndTime = _now().add(Duration(seconds: _remainingSeconds));
    await _scheduleCompletionAlarm(requestPermission: true);
    _startTicker();
    _startLockPolling();
  }

  Future<void> _selectAmbientSound(String soundId) async {
    final normalized = AmbientSoundCatalog.normalizeId(soundId);
    setState(() => _selectedSound = normalized);
    unawaited(
      ref
          .read(authControllerProvider.notifier)
          .updateDailySettings(sound: normalized),
    );
    if (normalized == AmbientSoundCatalog.silenceId) {
      await _ambientAudio.stop(fade: true);
    } else if (!_isPaused && !_isBreakMode) {
      await _ambientAudio.playScene(normalized, volume: _ambientVolume);
    }
  }

  Future<void> _engageStrictLock() async {
    final started = await _lockService.startStrictScreenLock();
    if (!mounted) return;
    setState(() {
      _strictLockRequested = true;
      _strictLockActive = started;
      if (started) {
        _lockBrokenEarly = false;
      }
    });
    if (started) {
      // Allow Android's system pinning confirmation dialog a moment before checking unpin.
      Future<void>.delayed(const Duration(seconds: 2), () async {
        if (!mounted || _finishing) return;
        final isLocked = await _lockService.isInStrictScreenLock();
        if (!mounted) return;
        setState(() {
          _confirmedPinEntered = isLocked;
          _strictLockActive = isLocked;
        });
      });
    }
  }

  Future<void> _toggleStrictLockFromHeader() async {
    if (_strictLockActive) {
      await _lockService.stopStrictScreenLock();
      await _lockService.enableWakelock();
      if (!mounted) return;
      setState(() {
        _strictLockActive = false;
        _confirmedPinEntered = false;
        _strictLockRequested = false;
      });
      return;
    }

    await _engageStrictLock();
    if (!mounted) return;
    if (!_strictLockActive) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Screen pinning requires Android App Pinning to be enabled in system security settings.',
          ),
        ),
      );
    }
  }

  void _startLockPolling() {
    _lockPollTimer?.cancel();
    _lockPollTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (!mounted || _finishing) return;
      _checkManualUnpin();
    });
  }

  Future<void> _checkManualUnpin() async {
    if (!_strictLockRequested || _finishing) return;
    final isLocked = await _lockService.isInStrictScreenLock();
    if (!mounted || _finishing) return;

    if (isLocked) {
      if (!_confirmedPinEntered || !_strictLockActive) {
        setState(() {
          _confirmedPinEntered = true;
          _strictLockActive = true;
          _lockBrokenEarly = false;
        });
      }
    } else if (_confirmedPinEntered && _strictLockActive) {
      // User manually unpinned FocusPath via Android system gesture!
      setState(() {
        _strictLockActive = false;
        _confirmedPinEntered = false;
        _lockBrokenEarly = true;
        _interrupted = true;
      });
      await ref.read(authControllerProvider.notifier).recordFocusPause();
    }
  }

  Future<void> _scheduleCompletionAlarm({
    required bool requestPermission,
  }) async {
    if (_isBreakMode || _isPaused || _remainingSeconds <= 0) return;
    final res = await _notificationService.scheduleFocusTimerCompletion(
      remaining: Duration(seconds: _remainingSeconds),
      taskTitle: widget.taskTitle,
      requestPermission: requestPermission,
    );
    if (mounted) {
      setState(() => _alarmResult = res);
    }
  }

  void _syncClockFromWallTime() {
    if (_isPaused || _targetEndTime == null || _finishing) return;
    final diff = _targetEndTime!.difference(_now()).inSeconds;
    if (diff <= 0) {
      _timer?.cancel();
      setState(() => _remainingSeconds = 0);
      if (_isBreakMode) {
        _finishBreak();
      } else {
        unawaited(_finishFocusSession());
      }
    } else if (diff != _remainingSeconds) {
      setState(() => _remainingSeconds = diff);
    }
  }

  void _startTicker() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || _finishing) {
        timer.cancel();
        return;
      }
      _syncClockFromWallTime();
    });
  }

  Future<void> _togglePause() async {
    if (_isBreakMode || _finishing) return;

    if (_isPaused) {
      setState(() {
        _isPaused = false;
        _activeRefocusContext = null;
        _targetEndTime = _now().add(Duration(seconds: _remainingSeconds));
      });
      if (_selectedSound != AmbientSoundCatalog.silenceId) {
        unawaited(_ambientAudio.resume(fade: true));
      }
      await _scheduleCompletionAlarm(requestPermission: false);
      _startTicker();
    } else {
      _timer?.cancel();
      setState(() {
        _isPaused = true;
        _activeRefocusContext = RefocusContext.pause;
        _targetEndTime = null;
        _interrupted = true;
      });
      unawaited(_ambientAudio.pause(fade: true));
      await _notificationService.cancelFocusTimerNotification();
      await ref.read(authControllerProvider.notifier).recordFocusPause();
    }
  }

  Future<void> _startBreak(int minutes) async {
    if (_isBreakMode || _finishing) return;
    _timer?.cancel();
    unawaited(_ambientAudio.pause(fade: true));
    await _notificationService.cancelFocusTimerNotification();
    setState(() {
      _savedFocusRemainingSeconds = _remainingSeconds;
      _isBreakMode = true;
      _activeBreakMinutes = minutes;
      _activeRefocusContext = minutes >= 25
          ? RefocusContext.longBreak25m
          : RefocusContext.shortBreak5m;
      _isPaused = false;
      _interrupted = true;
      _remainingSeconds = minutes * 60;
      _targetEndTime = _now().add(Duration(minutes: minutes));
    });
    _startTicker();
  }

  void _finishBreak() {
    if (!mounted) return;
    _timer?.cancel();
    setState(() {
      _isBreakMode = false;
      _isPaused = true;
      _activeRefocusContext = RefocusContext.pause;
      _targetEndTime = null;
      _remainingSeconds = _savedFocusRemainingSeconds ?? _initialSeconds;
      _savedFocusRemainingSeconds = null;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '$_activeBreakMinutes-min break complete — resume your focus block when ready.',
        ),
      ),
    );
  }

  /// Natural completion ONLY — invoked exclusively when the focus countdown reaches `00:00`.
  Future<void> _finishFocusSession() async {
    if (_finishing || _remainingSeconds > 0 || _isBreakMode) return;
    _finishing = true;
    _timer?.cancel();
    _lockPollTimer?.cancel();
    _holdUnlockTimer?.cancel();

    await _cleanupNativeHooks();

    final sfxEnabled = ref.read(appSettingsProvider).soundEffectsEnabled;
    // Play foreground completion chime directly via just_audio after stopping ambient audio,
    // without blocking session completion or navigation if the audio HAL is busy.
    // Silence the duplicate notification sound when foreground audio already handles it.
    if (sfxEnabled) {
      unawaited(_soundEffects.playFocusComplete(enabled: true));
    }
    await _notificationService.showFocusCompletionChime(
      taskTitle: widget.taskTitle,
      playSound: !sfxEnabled,
    );

    final feedback =
        await ref.read(authControllerProvider.notifier).completeFocusSession(
              title: widget.taskTitle,
              durationMinutes: widget.durationMinutes,
              interrupted: _interrupted,
              strictLockEnabled: _strictLockRequested,
              lockBrokenEarly: _lockBrokenEarly,
              linkedItemId: widget.linkedItemId,
              linkedItemType: widget.linkedItemType,
            );

    if (!mounted) return;
    Navigator.of(context).pop(feedback);
  }

  Future<void> _confirmAbandonSession() async {
    if (_finishing || _abandonDialogOpen) return;
    _abandonDialogOpen = true;
    final refreshActivity =
        ref.read(authControllerProvider).appState.refreshActivity;
    final abandonCoachLine = FocusCoachingEngine.buildRefocusMessage(
      context: RefocusContext.abandon,
      refreshActivity: refreshActivity,
    );
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: FocusPathColors.cardSurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'Abandon focus session?',
            style: TextStyle(
              color: FocusPathColors.ink,
              fontWeight: FontWeight.w800,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Ending before 00:00 stops your ambient sound, cancels the completion alarm, and exits without awarding XP or completing your task.',
                style: TextStyle(
                  color: FocusPathColors.mutedInk,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: FocusPathColors.subtleSurface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: FocusPathColors.borderLine),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.spa_outlined,
                      size: 16,
                      color: FocusPathColors.webDeepGreen,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        abandonCoachLine,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: FocusPathColors.ink,
                          height: 1.4,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text(
                'Keep focusing',
                style: TextStyle(
                  color: FocusPathColors.webDeepGreen,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text(
                'Abandon session',
                style: TextStyle(
                  color: FocusPathColors.errorCoral,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      );

      if (confirmed == true && mounted) {
        await _abandonSession();
      }
    } finally {
      _abandonDialogOpen = false;
    }
  }

  Future<void> _abandonSession() async {
    if (_finishing) return;
    _finishing = true;
    _timer?.cancel();
    _lockPollTimer?.cancel();
    _holdUnlockTimer?.cancel();
    await _cleanupNativeHooks();

    final focusRemaining = _isBreakMode
        ? (_savedFocusRemainingSeconds ?? _initialSeconds)
        : _remainingSeconds;
    final elapsedSeconds =
        (_initialSeconds - focusRemaining).clamp(0, _initialSeconds);

    await ref.read(authControllerProvider.notifier).recordFocusEarlyExit(
          title: widget.taskTitle,
          plannedMinutes: widget.durationMinutes,
          elapsedSeconds: elapsedSeconds,
          strictLockEnabled: _strictLockRequested,
          lockBrokenEarly: _lockBrokenEarly,
          linkedItemId: widget.linkedItemId,
          linkedItemType: widget.linkedItemType,
        );
    if (!mounted) return;
    Navigator.of(context).pop(null);
  }

  void _startHoldUnlock() {
    _holdUnlockTimer?.cancel();
    final startedAt = _now();
    _holdUnlockTimer = Timer.periodic(const Duration(milliseconds: 50), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final elapsed = _now().difference(startedAt).inMilliseconds;
      final progress = (elapsed / _emergencyHoldMillis).clamp(0.0, 1.0);
      setState(() => _holdUnlockProgress = progress);
      if (progress >= 1.0) {
        timer.cancel();
        setState(() => _holdUnlockProgress = 0.0);
        unawaited(_confirmAbandonSession());
      }
    });
  }

  void _cancelHoldUnlock() {
    _holdUnlockTimer?.cancel();
    if (mounted && _holdUnlockProgress > 0) {
      setState(() => _holdUnlockProgress = 0.0);
    }
  }

  String _formatClock(int totalSeconds) {
    final mins = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    final alarmStatusLabel = _alarmResult == null
        ? 'Completion alarm preparing'
        : _alarmResult!.scheduled
            ? (_alarmResult!.usedExactAlarm
                ? 'Exact completion alarm active'
                : 'Completion alarm active (inexact mode)')
            : (!_alarmResult!.permissionGranted
                ? 'Notification permission off'
                : 'Wakelock timer active');

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarDividerColor: Colors.transparent,
        systemNavigationBarContrastEnforced: false,
      ),
      child: Theme(
        data: FocusPathTheme.focusShieldDark(useGoogleFonts: false),
        child: PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && !_strictLockActive && !_finishing) {
              unawaited(_confirmAbandonSession());
            }
          },
          child: Scaffold(
          backgroundColor: FocusPathColors.focusShieldCanvas,
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                padding:
                    const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: (constraints.maxHeight - 36).clamp(0.0, 2000.0),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                  Row(
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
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
                                  size: 14,
                                  color: FocusPathColors.freshLeafGreen,
                                ),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    _strictLockActive
                                        ? 'STRICT LOCK ACTIVE'
                                        : 'FOCUS SHIELD',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 1.1,
                                      color: FocusPathColors.focusShieldMuted,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      InkWell(
                        onTap: _toggleStrictLockFromHeader,
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: _strictLockActive
                                ? FocusPathColors.primaryGreen
                                : FocusPathColors.focusShieldSurface,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: FocusPathColors.focusShieldMuted
                                  .withValues(alpha: 0.25),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _strictLockActive
                                    ? Icons.lock_open_rounded
                                    : Icons.push_pin_outlined,
                                size: 14,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                _strictLockActive ? 'Unpin' : 'Pin screen',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (!_strictLockActive) ...[
                        const SizedBox(width: 4),
                        IconButton(
                          onPressed: _confirmAbandonSession,
                          icon: const Icon(
                            Icons.close_rounded,
                            color: FocusPathColors.focusShieldMuted,
                          ),
                          tooltip: 'Abandon session',
                        ),
                      ],
                    ],
                  ),
                  if (_lockBrokenEarly) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF3A3521),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: FocusPathColors.highlightAmber
                              .withValues(alpha: 0.55),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.warning_amber_rounded,
                            size: 18,
                            color: FocusPathColors.highlightAmber,
                          ),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Text(
                              'Screen pinning was exited early. Your timer is still running.',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          TextButton(
                            onPressed: _engageStrictLock,
                            child: const Text(
                              'Re-pin',
                              style: TextStyle(
                                color: FocusPathColors.highlightAmber,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  Text(
                    _isBreakMode
                        ? (_activeBreakMinutes >= 25
                            ? 'LONG BREAK (25M)'
                            : 'SHORT BREAK')
                        : 'ONE THING AT A TIME',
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
                      fontSize: 25,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 26),
                  Text(
                    _formatClock(_remainingSeconds),
                    style: const TextStyle(
                      fontSize: 72,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 3,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    _isBreakMode
                        ? 'Step away and recharge. Return when the break timer ends.'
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
                  if (_activeRefocusContext != null) ...[
                    const SizedBox(height: 14),
                    _FocusShieldRefocusBanner(
                      message: FocusCoachingEngine.buildRefocusMessage(
                        context: _activeRefocusContext!,
                        refreshActivity: ref.watch(
                          authControllerProvider
                              .select((s) => s.appState.refreshActivity),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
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
                          onPressed: () => _startBreak(5),
                        ),
                      if (!_isBreakMode)
                        FocusPathButton(
                          label: 'Take a 25m break',
                          icon: Icons.self_improvement_outlined,
                          variant: FocusPathButtonVariant.secondary,
                          onPressed: () => _startBreak(25),
                        ),
                      if (_isBreakMode)
                        FocusPathButton(
                          label: 'Back to focus block',
                          icon: Icons.play_arrow_rounded,
                          onPressed: _finishBreak,
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  if (_strictLockActive)
                    GestureDetector(
                      onLongPressStart: (_) => _startHoldUnlock(),
                      onLongPressEnd: (_) => _cancelHoldUnlock(),
                      onLongPressCancel: _cancelHoldUnlock,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 320),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            color: FocusPathColors.focusShieldSurface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: FocusPathColors.focusShieldMuted
                                  .withValues(alpha: 0.35),
                            ),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(
                                    Icons.lock_open_rounded,
                                    size: 16,
                                    color: FocusPathColors.focusShieldMuted,
                                  ),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      _holdUnlockProgress > 0
                                          ? 'Keep holding to unlock…'
                                          : 'Hold 3s to emergency unlock',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: FocusPathColors.focusShieldMuted,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (_holdUnlockProgress > 0) ...[
                                const SizedBox(height: 8),
                                FocusPathProgressBar(
                                  value: _holdUnlockProgress,
                                  height: 6,
                                  fillColor: FocusPathColors.highlightAmber,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    )
                  else
                    TextButton.icon(
                      onPressed: _confirmAbandonSession,
                      icon: const Icon(
                        Icons.stop_circle_outlined,
                        color: FocusPathColors.focusShieldMuted,
                        size: 18,
                      ),
                      label: const Text(
                        'End early / Abandon session',
                        style: TextStyle(
                          color: FocusPathColors.focusShieldMuted,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                    decoration: BoxDecoration(
                      color: FocusPathColors.focusShieldSurface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: FocusPathColors.focusShieldMuted
                            .withValues(alpha: 0.2),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.graphic_eq_rounded,
                              size: 15,
                              color: FocusPathColors.freshLeafGreen,
                            ),
                            const SizedBox(width: 6),
                            const Text(
                              'AMBIENT SOUND',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.3,
                                color: FocusPathColors.focusShieldMuted,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              AmbientSoundCatalog.byId(_selectedSound).label,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: AmbientSoundCatalog.scenes.map((scene) {
                            final selected = _selectedSound == scene.id;
                            return InkWell(
                              onTap: () => _selectAmbientSound(scene.id),
                              borderRadius: BorderRadius.circular(18),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? FocusPathColors.primaryGreen
                                      : FocusPathColors.focusShieldCanvas,
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: selected
                                        ? FocusPathColors.freshLeafGreen
                                        : FocusPathColors.focusShieldMuted
                                            .withValues(alpha: 0.25),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      scene.icon,
                                      size: 13.5,
                                      color: selected
                                          ? Colors.white
                                          : FocusPathColors.focusShieldMuted,
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      scene.label,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: selected
                                            ? Colors.white
                                            : FocusPathColors.focusShieldMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                        if (_selectedSound !=
                            AmbientSoundCatalog.silenceId) ...[
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              const Icon(
                                Icons.volume_down_rounded,
                                size: 16,
                                color: FocusPathColors.focusShieldMuted,
                              ),
                              Expanded(
                                child: SliderTheme(
                                  data: SliderTheme.of(context).copyWith(
                                    trackHeight: 3,
                                    thumbShape: const RoundSliderThumbShape(
                                      enabledThumbRadius: 7,
                                    ),
                                  ),
                                  child: Slider(
                                    value: _ambientVolume,
                                    min: 0.0,
                                    max: 1.0,
                                    activeColor: FocusPathColors.freshLeafGreen,
                                    inactiveColor: FocusPathColors
                                        .focusShieldMuted
                                        .withValues(alpha: 0.25),
                                    onChanged: (v) {
                                      setState(() => _ambientVolume = v);
                                      unawaited(_ambientAudio.setVolume(v));
                                    },
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: 34,
                                child: Text(
                                  '${(_ambientVolume * 100).round()}%',
                                  textAlign: TextAlign.right,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: FocusPathColors.focusShieldMuted,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.notifications_active_outlined,
                        size: 14,
                        color: FocusPathColors.focusShieldMuted,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          alarmStatusLabel,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            color: FocusPathColors.focusShieldMuted
                                .withValues(alpha: 0.85),
                          ),
                        ),
                      ),
                    ],
                  ),
                    ],
                  ),
                ),
              ),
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
    final container = ProviderScope.containerOf(context, listen: false);
    final refreshActivity =
        container.read(authControllerProvider).appState.refreshActivity;
    final coaching = FocusCoachingEngine.buildRefocusMessage(
      context: RefocusContext.abandon,
      refreshActivity: refreshActivity,
    );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Session ended early (no XP awarded). $coaching',
        ),
        duration: const Duration(seconds: 5),
      ),
    );
    return;
  }

  await showMascotCelebrationOverlay(
    context,
    sessionLabel: 'Focus session complete',
    xpEarned: result.xpEarned,
    taskTitle: taskTitle,
  );

  if (!context.mounted) return;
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

class _FocusShieldRefocusBanner extends StatelessWidget {
  const _FocusShieldRefocusBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: FocusPathColors.focusShieldSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: FocusPathColors.freshLeafGreen.withValues(alpha: 0.45),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.spa_outlined,
            size: 18,
            color: FocusPathColors.freshLeafGreen,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'REFOCUS COACH',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.2,
                    color: FocusPathColors.freshLeafGreen,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  message,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: Colors.white,
                    height: 1.45,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
