import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/services/ambient_audio_service.dart';
import '../../../core/services/app_settings_controller.dart';
import '../../../core/services/focus_shield_lock_service.dart';
import '../../../core/services/home_widget_sync_service.dart';
import '../../../core/services/local_state_storage.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/services/secure_token_storage.dart';
import '../../../core/services/sound_effects_service.dart';
import '../../../core/widgets/custom_avatar_model.dart';
import '../../../core/widgets/focuspath_avatar.dart';
import '../../coaching/domain/focus_coaching_engine.dart';
import '../../goals/data/ai_repository.dart';
import '../../partners/data/partner_repository.dart';
import '../../roadmap/domain/roadmap_stage.dart';
import '../../state/data/app_state_repository.dart';
import '../../state/domain/app_state_model.dart';
import '../../state/domain/partner_models.dart';
import '../data/auth_repository.dart';
import '../domain/auth_account.dart';

enum AuthStatus {
  restoring,
  unauthenticated,
  authenticated,
  guest,
}

class CompletionFeedback {
  const CompletionFeedback({
    required this.xpEarned,
    this.unlockedStage,
  });

  final int xpEarned;
  final RoadmapStage? unlockedStage;
}

class AuthSessionState {
  const AuthSessionState({
    required this.status,
    required this.appState,
    this.account,
    this.isBusy = false,
    this.isSyncingState = false,
    this.generatingGoalIds = const {},
    this.errorMessage,
    this.infoMessage,
  });

  factory AuthSessionState.initial() => AuthSessionState(
        status: AuthStatus.restoring,
        appState: FocusPathAppState.empty(),
      );

  final AuthStatus status;
  final AuthAccount? account;
  final FocusPathAppState appState;
  final bool isBusy;
  final bool isSyncingState;
  final Set<String> generatingGoalIds;
  final String? errorMessage;
  final String? infoMessage;

  bool get isSignedIn =>
      status == AuthStatus.authenticated || status == AuthStatus.guest;

  bool get isGuest => status == AuthStatus.guest;

  AuthSessionState copyWith({
    AuthStatus? status,
    AuthAccount? account,
    bool clearAccount = false,
    FocusPathAppState? appState,
    bool? isBusy,
    bool? isSyncingState,
    Set<String>? generatingGoalIds,
    String? errorMessage,
    bool clearError = false,
    String? infoMessage,
    bool clearInfo = false,
  }) {
    return AuthSessionState(
      status: status ?? this.status,
      account: clearAccount ? null : (account ?? this.account),
      appState: appState ?? this.appState,
      isBusy: isBusy ?? this.isBusy,
      isSyncingState: isSyncingState ?? this.isSyncingState,
      generatingGoalIds: generatingGoalIds ?? this.generatingGoalIds,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      infoMessage: clearInfo ? null : (infoMessage ?? this.infoMessage),
    );
  }
}

final secureTokenStorageProvider = Provider<SecureTokenStorage>(
  (ref) => SecureTokenStorage(),
);

final localStateStorageProvider = Provider<LocalStateStorage>(
  (ref) => const LocalStateStorage(),
);

final notificationServiceProvider = Provider<NotificationService>(
  (ref) => NotificationService(),
);

final focusShieldLockServiceProvider = Provider<FocusShieldLockService>(
  (ref) => const FocusShieldLockService(),
);

final homeWidgetSyncServiceProvider = Provider<HomeWidgetSyncService>(
  (ref) => HomeWidgetSyncService(),
);

final ambientAudioServiceProvider = Provider<AmbientAudioService>((ref) {
  final service = AmbientAudioService();
  ref.onDispose(() {
    unawaited(service.dispose());
  });
  return service;
});

final soundEffectsServiceProvider = Provider<SoundEffectsService>((ref) {
  final service = SoundEffectsService();
  ref.onDispose(() {
    unawaited(service.dispose());
  });
  return service;
});

final apiClientProvider = Provider<ApiClient>(
  (ref) => ApiClient(tokenStorage: ref.watch(secureTokenStorageProvider)),
);

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(apiClient: ref.watch(apiClientProvider)),
);

final appStateRepositoryProvider = Provider<AppStateRepository>(
  (ref) => AppStateRepository(apiClient: ref.watch(apiClientProvider)),
);

final aiRepositoryProvider = Provider<AiRepository>(
  (ref) => AiRepository(apiClient: ref.watch(apiClientProvider)),
);

final partnerRepositoryProvider = Provider<PartnerRepository>(
  (ref) => PartnerRepository(apiClient: ref.watch(apiClientProvider)),
);

final authControllerProvider =
    NotifierProvider<AuthController, AuthSessionState>(AuthController.new);

class AuthController extends Notifier<AuthSessionState> {
  Future<void> _syncQueue = Future<void>.value();
  Future<void>? _restoreFuture;
  final _random = Random();

  @override
  AuthSessionState build() {
    Future.microtask(ensureSessionRestored);
    return AuthSessionState.initial();
  }

  /// Ensures session restoration runs once and returns the shared in-flight Future
  /// so `SplashScreen` can await it in parallel with the launch animation via `Future.wait`.
  Future<void> ensureSessionRestored() {
    if (state.status != AuthStatus.restoring) return Future<void>.value();
    return _restoreFuture ??= restoreSession().whenComplete(() {
      _restoreFuture = null;
    });
  }

  SecureTokenStorage get _tokenStorage => ref.read(secureTokenStorageProvider);
  LocalStateStorage get _localStorage => ref.read(localStateStorageProvider);
  AuthRepository get _authRepository => ref.read(authRepositoryProvider);
  AppStateRepository get _stateRepository =>
      ref.read(appStateRepositoryProvider);
  AiRepository get _aiRepository => ref.read(aiRepositoryProvider);
  NotificationService get _notifications =>
      ref.read(notificationServiceProvider);
  HomeWidgetSyncService get _homeWidgetSync =>
      ref.read(homeWidgetSyncServiceProvider);

  String _makeId(String prefix) {
    final ts = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
    final rand = _random.nextInt(1 << 20).toRadixString(36);
    return '$prefix$ts$rand';
  }

  int _notificationIdForItem(String id) => 2000 + (id.hashCode.abs() % 900);

  String _nowTimeLabel() {
    final now = DateTime.now();
    return '${now.hour.toString().padLeft(2, '0')}:'
        '${now.minute.toString().padLeft(2, '0')}';
  }

  Future<void> restoreSession() async {
    try {
      final savedAccount = await _tokenStorage.readAccount();
      if (savedAccount == null) {
        state = state.copyWith(
          status: AuthStatus.unauthenticated,
          clearAccount: true,
          appState: FocusPathAppState.empty(),
        );
        return;
      }

      if (savedAccount.isGuest) {
        final guestState = await _localStorage.loadGuestState();
        state = state.copyWith(
          status: AuthStatus.guest,
          account: savedAccount,
          appState: guestState,
          clearError: true,
          clearInfo: true,
        );
        unawaited(syncHomeWidgets());
        return;
      }

      if (!savedAccount.isAuthenticated) {
        await _tokenStorage.clear();
        state = state.copyWith(
          status: AuthStatus.unauthenticated,
          clearAccount: true,
          appState: FocusPathAppState.empty(),
        );
        return;
      }

      await _enterAuthenticatedAccount(savedAccount);
    } catch (_) {
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        clearAccount: true,
        appState: FocusPathAppState.empty(),
      );
    }
  }

  Future<void> signIn({
    required String email,
    required String password,
  }) async {
    state = state.copyWith(isBusy: true, clearError: true, clearInfo: true);
    try {
      final account = await _authRepository.login(
        email: email,
        password: password,
      );
      await _tokenStorage.saveAccount(account);
      await _enterAuthenticatedAccount(account);
    } on ApiException catch (error) {
      state = state.copyWith(
        isBusy: false,
        errorMessage: ApiClient.sanitizeMessage(
          error.message,
          statusCode: error.statusCode,
        ),
      );
    } catch (_) {
      state = state.copyWith(
        isBusy: false,
        errorMessage: ApiClient.offlineMessage,
      );
    }
  }

  Future<bool> signUp({
    required String name,
    required String email,
    required String password,
    String username = '',
  }) async {
    state = state.copyWith(isBusy: true, clearError: true, clearInfo: true);
    try {
      final outcome = await _authRepository.signUp(
        name: name,
        email: email,
        password: password,
        username: username,
      );

      if (outcome.requiresEmailConfirmation || outcome.account == null) {
        state = state.copyWith(
          isBusy: false,
          infoMessage:
              'Account created! Verify your email if required, then sign in.',
        );
        return true;
      }

      final account = outcome.account!;
      await _tokenStorage.saveAccount(account);
      await _enterAuthenticatedAccount(account, isBrandNewAccount: true);
      return false;
    } on ApiException catch (error) {
      state = state.copyWith(
        isBusy: false,
        errorMessage: ApiClient.sanitizeMessage(
          error.message,
          statusCode: error.statusCode,
        ),
      );
      return false;
    } catch (_) {
      state = state.copyWith(
        isBusy: false,
        errorMessage: ApiClient.offlineMessage,
      );
      return false;
    }
  }

  /// Enters local-only Guest Mode with sample data.
  /// Strictly never calls `/api/state` or `/api/partners/*`.
  Future<void> continueAsGuest() async {
    state = state.copyWith(isBusy: true, clearError: true, clearInfo: true);
    final guestAccount = AuthAccount.guest();
    await _tokenStorage.saveAccount(guestAccount);
    final guestState = await _localStorage.loadGuestState();

    state = state.copyWith(
      status: AuthStatus.guest,
      account: guestAccount,
      appState: guestState,
      isBusy: false,
      isSyncingState: false,
      clearError: true,
      clearInfo: true,
    );
    unawaited(syncHomeWidgets());
  }

  Future<void> refreshRemoteState() async {
    final account = state.account;
    if (account == null || account.isGuest || !account.isAuthenticated) return;

    state = state.copyWith(isSyncingState: true, clearError: true);
    try {
      final remote = await _stateRepository.fetchRemoteState();
      final resolved = _resolveAuthenticatedState(
        account: account,
        remote: remote,
        cached: state.appState,
      );

      if (account.userId != null) {
        await _localStorage.saveAccountCache(account.userId!, resolved);
      }

      if (remote == null) {
        await _stateRepository.saveRemoteState(resolved);
      }

      state = state.copyWith(
        appState: resolved,
        isSyncingState: false,
      );
      unawaited(syncHomeWidgets());
    } on ApiException catch (error) {
      final clean = ApiClient.sanitizeMessage(
        error.message,
        statusCode: error.statusCode,
      );
      state = state.copyWith(
        isSyncingState: false,
        infoMessage: 'Offline cache active ($clean)',
      );
    } catch (_) {
      state = state.copyWith(
        isSyncingState: false,
        infoMessage: 'Offline cache active. Pull to retry sync when online.',
      );
    }
  }

  Future<void> signOut() async {
    final current = state.account;
    state = state.copyWith(isBusy: true, clearError: true, clearInfo: true);

    String? signOutNote;
    if (current != null && !current.isGuest && current.isAuthenticated) {
      try {
        await _syncQueue;
        await _authRepository.logout();
      } on ApiException {
        signOutNote = 'Signed out on this device (offline).';
      } catch (_) {
        signOutNote = 'Signed out on this device.';
      }
    }

    await _tokenStorage.clear();
    await _notifications.cancelDailyStreakReminder();
    state = AuthSessionState(
      status: AuthStatus.unauthenticated,
      appState: FocusPathAppState.empty(),
      infoMessage: signOutNote ?? 'You have signed out.',
    );
    unawaited(syncHomeWidgets());
  }

  /// Pushes the latest FocusPath snapshot (streak, XP, 7-day dots, daily progress,
  /// active shared-goal buddy, and next suggested task) to all 3 Android home-screen widgets.
  Future<FocusWidgetSnapshot> syncHomeWidgets({DateTime? now}) {
    return _homeWidgetSync.syncFromAppState(state.appState, now: now);
  }

  /// True when the user has already logged a streak-qualifying action today.
  bool get hasCompletedStreakActionToday {
    final today = FocusPathAppState.todayKey();
    final app = state.appState;
    return app.lastRewardDate == today || app.activeDays.contains(today);
  }

  /// Returns the display name of an active Study Partner on a Shared Goal, if any.
  String? get activeSharedGoalPartnerName {
    for (final g in state.appState.goals) {
      if (g.isSharedGoal && g.status != 'done') {
        final name = g.sharedWith?.name.trim() ?? '';
        if (name.isNotEmpty) return name;
        final handle = g.sharedWith?.username.trim() ?? '';
        if (handle.isNotEmpty) return '@$handle';
      }
    }
    return null;
  }

  /// Syncs the zero-background-drain local daily streak & shared-goal notification.
  /// Automatically cancels today's alarm and schedules tomorrow's once today is done.
  Future<NotificationScheduleResult> syncSmartDailyStreakReminder({
    bool requestPermission = false,
    DateTime? nowOverride,
  }) async {
    if (!state.isSignedIn) {
      await _notifications.cancelDailyStreakReminder();
      return const NotificationScheduleResult(scheduled: false);
    }

    final settings = ref.read(appSettingsProvider);
    return _notifications.scheduleSmartDailyStreakReminder(
      enabled: settings.streakReminderEnabled,
      hour: settings.streakReminderHour,
      minute: settings.streakReminderMinute,
      completedToday: hasCompletedStreakActionToday,
      streak: state.appState.streak,
      activePartnerName: activeSharedGoalPartnerName,
      nowOverride: nowOverride,
      requestPermission: requestPermission,
    );
  }

  /// Pins or unpins a progression badge to the user's Profile hero card.
  /// Stored inside `appState.extraFields['pinnedBadgeId']` (zero Supabase schema changes)
  /// and mirrored to local `AppSettingsController`.
  Future<void> setPinnedBadge(String? badgeId) async {
    final nextExtras = Map<String, dynamic>.from(state.appState.extraFields);
    if (badgeId == null || badgeId.isEmpty) {
      nextExtras.remove('pinnedBadgeId');
    } else {
      nextExtras['pinnedBadgeId'] = badgeId;
    }
    await ref.read(appSettingsProvider.notifier).setPinnedBadgeId(badgeId);
    await _persistState(state.appState.copyWith(extraFields: nextExtras));
  }

  void clearMessages() {
    state = state.copyWith(clearError: true, clearInfo: true);
  }

  // =========================================================================
  // GOALS & AI ROADMAP MUTATIONS
  // =========================================================================

  Future<GoalSummary> createGoal({
    required String title,
    String why = '',
  }) async {
    final trimmedTitle = title.trim();
    final trimmedWhy = why.trim();
    final today = FocusPathAppState.todayKey();
    final newGoal = GoalSummary(
      id: _makeId('g'),
      title: trimmedTitle,
      why: trimmedWhy,
      shortMilestone:
          'Complete an initial focused practice session toward "$trimmedTitle" and record what you can do.',
      midMilestone:
          'Practise "$trimmedTitle" consistently and apply the skill in increasingly independent tasks.',
      longMilestone: 'Reach the goal you set: "$trimmedTitle".',
      completedStages: const [0, 1],
      status: 'active',
      createdAt: today,
      roadmapNeedsGeneration: true,
    );

    final updatedGoals = [newGoal, ...state.appState.goals];
    final nextState = state.appState.copyWith(
      goals: updatedGoals,
      activeGoalId: newGoal.id,
      completedStages: const [0, 1],
    );
    await _persistState(nextState);

    unawaited(generateGoalRoadmap(newGoal.id));
    return newGoal;
  }

  Future<bool> generateGoalRoadmap(String goalId) async {
    if (state.generatingGoalIds.contains(goalId)) return false;
    final goal = state.appState.goals.cast<GoalSummary?>().firstWhere(
          (g) => g?.id == goalId,
          orElse: () => null,
        );
    if (goal == null) return false;

    state = state.copyWith(
      generatingGoalIds: {...state.generatingGoalIds, goalId},
    );

    try {
      final roadmap = await _aiRepository.generateRoadmap(
        title: goal.title,
        why: goal.why,
      );

      final updatedGoals = state.appState.goals.map((g) {
        if (g.id != goalId) return g;
        final shortDesc = roadmap.shortMilestones.isNotEmpty &&
                roadmap.shortMilestones.first.description.trim().isNotEmpty
            ? roadmap.shortMilestones.first.description.trim()
            : g.shortMilestone;
        final midDesc = roadmap.midMilestone?.description.trim().isNotEmpty == true
            ? roadmap.midMilestone!.description.trim()
            : g.midMilestone;
        final longDesc =
            roadmap.longMilestone?.description.trim().isNotEmpty == true
                ? roadmap.longMilestone!.description.trim()
                : g.longMilestone;
        final nextStep =
            g.nextStep.isEmpty && roadmap.tasks.isNotEmpty
                ? roadmap.tasks.first
                : g.nextStep;

        return g.copyWith(
          roadmap: roadmap,
          shortMilestone: shortDesc,
          midMilestone: midDesc,
          longMilestone: longDesc,
          nextStep: nextStep,
          roadmapNeedsGeneration: false,
          roadmapGenerationFailed: false,
        );
      }).toList();

      await _persistState(state.appState.copyWith(goals: updatedGoals));
      return true;
    } catch (_) {
      final updatedGoals = state.appState.goals.map((g) {
        if (g.id != goalId) return g;
        return g.copyWith(roadmapGenerationFailed: true);
      }).toList();
      await _persistState(state.appState.copyWith(goals: updatedGoals));
      return false;
    } finally {
      final nextGenerating = {...state.generatingGoalIds}..remove(goalId);
      state = state.copyWith(generatingGoalIds: nextGenerating);
    }
  }

  Future<String?> updateGoal(
    String goalId, {
    String? title,
    String? why,
    String? targetDate,
    String? status,
    String? nextStep,
  }) async {
    final target = state.appState.goals.cast<GoalSummary?>().firstWhere(
          (g) => g?.id == goalId,
          orElse: () => null,
        );
    if (target == null) return 'Goal not found.';

    if (status == 'done' && !target.allMilestonesComplete) {
      return 'A goal is achieved once all three milestones reach 100%.';
    }

    final trimmedTitle = title?.trim();
    if (trimmedTitle != null && trimmedTitle.isEmpty) {
      return 'Goal name cannot be empty.';
    }

    final updatedGoals = state.appState.goals.map((g) {
      if (g.id != goalId) return g;
      return g.copyWith(
        title: trimmedTitle ?? g.title,
        why: why != null ? why.trim() : g.why,
        targetDate: targetDate ?? g.targetDate,
        status: status ?? g.status,
        nextStep: nextStep ?? g.nextStep,
      );
    }).toList();

    await _persistState(state.appState.copyWith(goals: updatedGoals));
    return null;
  }

  Future<void> addGoalLog(String goalId, String note) async {
    final trimmed = note.trim();
    if (trimmed.isEmpty) return;

    final today = FocusPathAppState.todayKey();
    final updatedGoals = state.appState.goals.map((g) {
      if (g.id != goalId) return g;
      final entry = GoalLogEntry(
        date: today,
        text: trimmed,
        progress: g.progress,
      );
      return g.copyWith(log: [entry, ...g.log]);
    }).toList();

    await _persistState(state.appState.copyWith(goals: updatedGoals));
  }

  Future<void> deleteGoal(String goalId) async {
    final remaining = state.appState.goals.where((g) => g.id != goalId).toList();
    final nextActiveId = state.appState.activeGoalId == goalId
        ? (remaining.isNotEmpty ? remaining.first.id : null)
        : state.appState.activeGoalId;

    await _persistState(
      state.appState.copyWith(
        goals: remaining,
        activeGoalId: nextActiveId,
        clearActiveGoalId: nextActiveId == null,
        completedStages: remaining.isNotEmpty
            ? remaining.first.completedStages
            : const [],
      ),
    );
  }

  Future<void> setActiveGoal(String goalId) async {
    final goal = state.appState.goals.cast<GoalSummary?>().firstWhere(
          (g) => g?.id == goalId,
          orElse: () => null,
        );
    if (goal == null) return;
    await _persistState(
      state.appState.copyWith(
        activeGoalId: goal.id,
        completedStages: goal.completedStages,
      ),
    );
  }

  // =========================================================================
  // ROADMAP STAGES & MILESTONE SUGGESTIONS
  // =========================================================================

  Future<void> saveStageNote(int stageIndex, String note) async {
    final updatedNotes = Map<String, String>.from(state.appState.stageNotes)
      ..['$stageIndex'] = note;
    if (stageIndex == 3) {
      final updatedExtras =
          Map<String, dynamic>.from(state.appState.extraFields)
            ..['stage4Reflection'] = note.trim();
      await _persistState(
        state.appState.copyWith(
          stageNotes: updatedNotes,
          extraFields: updatedExtras,
        ),
      );
      return;
    }
    await _persistState(state.appState.copyWith(stageNotes: updatedNotes));
  }

  /// Persists the unlocked Stage 4 reflection so Stage 5 ("Protect your energy")
  /// and Weekend Review AI coaching adapt directly to how the user felt & worked.
  Future<void> saveStage4Reflection(String reflection) async {
    final cleaned = reflection.trim();
    final updatedNotes = Map<String, String>.from(state.appState.stageNotes)
      ..['3'] = cleaned;
    final updatedExtras = Map<String, dynamic>.from(state.appState.extraFields)
      ..['stage4Reflection'] = cleaned;
    await _persistState(
      state.appState.copyWith(
        stageNotes: updatedNotes,
        extraFields: updatedExtras,
      ),
    );
  }

  /// Persists the user's preferred recharge / refocus activity for Focus Shield
  /// pause, 5-min break, 25-min break, and abandon coaching suggestions.
  Future<void> saveRefreshActivity(String activity) async {
    final cleaned = activity.trim();
    final updatedExtras = Map<String, dynamic>.from(state.appState.extraFields);
    if (cleaned.isEmpty) {
      updatedExtras.remove('refreshActivity');
    } else {
      updatedExtras['refreshActivity'] = cleaned;
    }
    await _persistState(state.appState.copyWith(extraFields: updatedExtras));
  }

  /// Generates and caches a personalized AI break rule based on `stage4Reflection`,
  /// focus/abandonment history, Peak Focus window, and `refreshActivity`.
  Future<String> generateAndSaveAiBreakRule() async {
    final allowNetwork =
        !state.isGuest && (state.account?.isAuthenticated ?? false);
    final rule = await _aiRepository.generateBreakRule(
      appState: state.appState,
      allowNetwork: allowNetwork,
    );
    final updatedExtras = Map<String, dynamic>.from(state.appState.extraFields)
      ..['aiBreakRule'] = rule
      ..['aiBreakRuleGeneratedAt'] = FocusPathAppState.todayKey();
    await _persistState(state.appState.copyWith(extraFields: updatedExtras));
    return rule;
  }

  /// Evaluates and caches the automated Weekend Review (refreshes automatically
  /// on Saturday/Sunday or when explicitly requested on weekend).
  Future<WeekendReviewReport> refreshWeekendReview({
    DateTime? now,
    bool forceRefresh = false,
  }) async {
    final current = now ?? DateTime.now();
    final baseReport = FocusCoachingEngine.evaluateWeekendReview(
      state.appState,
      now: current,
    );
    if (!baseReport.isWeekendNow && !forceRefresh) {
      return baseReport;
    }

    final allowNetwork =
        !state.isGuest && (state.account?.isAuthenticated ?? false);
    final aiAdjustments = await _aiRepository.generateWeekendGoalAdjustments(
      appState: state.appState,
      stats: baseReport.stats,
      allowNetwork: allowNetwork,
    );
    final enriched = FocusCoachingEngine.evaluateWeekendReview(
      state.appState,
      now: current,
      aiAdjustmentsOverride: aiAdjustments,
    );

    final updatedExtras = Map<String, dynamic>.from(state.appState.extraFields)
      ..['weekendReviewSnapshot'] = enriched.toSnapshotJson();
    await _persistState(state.appState.copyWith(extraFields: updatedExtras));
    return enriched;
  }

  Future<RoadmapStage?> completeRoadmapStage(int stageIndex) async {
    final activeGoal = state.appState.activeGoal;
    if (!RoadmapStage.isUnlocked(stageIndex, activeGoal)) return null;

    final currentCompleted = List<int>.from(state.appState.activeCompletedStages);
    if (currentCompleted.contains(stageIndex)) return null;

    currentCompleted.add(stageIndex);
    final updatedCompleted = currentCompleted.toSet().toList()..sort();

    final today = FocusPathAppState.todayKey();
    final lastDone = state.appState.lastDone;
    var nextStreak = state.appState.streak;
    if (lastDone != today) {
      if (lastDone != null && lastDone.isNotEmpty) {
        final prevDate = DateTime.tryParse('${lastDone}T12:00:00');
        final curDate = DateTime.tryParse('${today}T12:00:00');
        if (prevDate != null && curDate != null) {
          final diffDays = curDate.difference(prevDate).inDays;
          nextStreak = diffDays == 1 ? nextStreak + 1 : 1;
        } else {
          nextStreak = 1;
        }
      } else {
        nextStreak = 1;
      }
    }

    final updatedActiveDays = <String>{
      ...state.appState.activeDays,
      today,
    }.toList();

    final updatedGoals = activeGoal == null
        ? state.appState.goals
        : state.appState.goals.map((g) {
            if (g.id != activeGoal.id) return g;
            return g.copyWith(completedStages: updatedCompleted);
          }).toList();

    final stage = RoadmapStage.all[stageIndex];
    final historyEntry = <String, dynamic>{
      'type': 'stage',
      'title': stage.title,
      'date': today,
      'time': _nowTimeLabel(),
      'xp': 20,
      'minutes': 10,
      if (activeGoal != null) 'goalId': activeGoal.id,
    };

    await _persistState(
      state.appState.copyWith(
        xp: state.appState.xp + 20,
        streak: nextStreak,
        lastDone: today,
        activeDays: updatedActiveDays,
        completedStages: updatedCompleted,
        goals: updatedGoals,
        history: [historyEntry, ...state.appState.history],
      ),
    );

    final updatedGoal = activeGoal == null
        ? null
        : state.appState.goals.cast<GoalSummary?>().firstWhere(
              (g) => g?.id == activeGoal.id,
              orElse: () => null,
            );
    final nextIdx = RoadmapStage.nextSuggestedIndex(
      updatedGoal,
      updatedCompleted,
    );
    return nextIdx != null ? RoadmapStage.all[nextIdx] : null;
  }

  Future<void> addMilestoneSuggestion({
    required String goalId,
    required String milestoneType,
    required String milestoneTitle,
    required String kind,
    required MilestoneActionSuggestion suggestion,
  }) async {
    if (kind == 'task') {
      await createTodo(
        title: suggestion.title,
        priority: suggestion.priority,
        date: FocusPathAppState.todayKey(),
        duration: suggestion.duration,
        notes: suggestion.description,
        reminder: false,
        goalId: goalId,
        milestoneType: milestoneType,
        milestoneTitle: milestoneTitle,
      );
    } else {
      await createPractice(
        title: suggestion.title,
        priority: suggestion.priority,
        date: FocusPathAppState.todayKey(),
        duration: suggestion.duration,
        cadence: 'daily',
        plan: suggestion.description,
        goalId: goalId,
        milestoneType: milestoneType,
        milestoneTitle: milestoneTitle,
      );
    }
  }

  // =========================================================================
  // PERSONAL + AI TO-DOS (FULL CRUD, CHECKBOXES, XP, REMINDERS)
  // =========================================================================

  Future<Map<String, dynamic>> createTodo({
    required String title,
    String priority = 'medium',
    String? date,
    String time = '',
    int duration = 25,
    String notes = '',
    bool reminder = false,
    String? goalId,
    String? milestoneType,
    String? milestoneTitle,
  }) async {
    final today = FocusPathAppState.todayKey();
    final resolvedDate = (date != null && date.isNotEmpty) ? date : today;
    final id = _makeId('x');
    final task = <String, dynamic>{
      'id': id,
      'title': title.trim(),
      'priority': const ['high', 'medium', 'low'].contains(priority)
          ? priority
          : 'medium',
      'date': resolvedDate,
      'time': time.trim(),
      'duration': duration,
      'notes': notes.trim(),
      'reminder': reminder,
      'done': false,
      'createdAt': today,
      'reminded': false,
      'goalId': goalId ?? state.appState.activeGoal?.id,
      'milestoneType': ?milestoneType,
      'milestoneTitle': ?milestoneTitle,
    };

    await _persistState(
      state.appState.copyWith(todos: [task, ...state.appState.todos]),
    );

    if (reminder) {
      unawaited(_scheduleItemNotification(task, kind: 'todo'));
    }
    return task;
  }

  Future<void> updateTodo({
    required String id,
    required String title,
    required String priority,
    required String date,
    required String time,
    required int duration,
    required String notes,
    required bool reminder,
    String? goalId,
  }) async {
    Map<String, dynamic>? updatedItem;
    final updatedTodos = state.appState.todos.map((item) {
      if (item['id']?.toString() != id) return item;
      final next = <String, dynamic>{
        ...item,
        'title': title.trim(),
        'priority': priority,
        'date': date,
        'time': time.trim(),
        'duration': duration,
        'notes': notes.trim(),
        'reminder': reminder,
        'goalId': goalId,
      };
      updatedItem = next;
      return next;
    }).toList();

    await _persistState(state.appState.copyWith(todos: updatedTodos));

    if (updatedItem != null) {
      if (reminder) {
        await _scheduleItemNotification(updatedItem!, kind: 'todo');
      } else {
        await _notifications.cancelNotification(_notificationIdForItem(id));
      }
    }
  }

  /// Toggles a To-Do checkbox immediately.
  /// Checking awards +15 XP (first completion), updates goal/milestone progress,
  /// updates daily streak/activeDays, and syncs to Supabase / Guest storage.
  Future<CompletionFeedback?> toggleTodo(String id, bool done) async {
    final idx = state.appState.todos.indexWhere((t) => t['id']?.toString() == id);
    if (idx == -1) return null;

    final existing = state.appState.todos[idx];
    if (!done) {
      final updated = <String, dynamic>{
        ...existing,
        'done': false,
        'completedAt': null,
      };
      final nextTodos = List<Map<String, dynamic>>.from(state.appState.todos)
        ..[idx] = updated;
      await _persistState(state.appState.copyWith(todos: nextTodos));
      return null;
    }

    if (existing['done'] == true) return null;

    final alreadyRewarded = existing['xpAwarded'] == true;
    final today = FocusPathAppState.todayKey();
    final updated = <String, dynamic>{
      ...existing,
      'done': true,
      'completedAt': today,
      'xpAwarded': true,
      'goalProgressRecorded': true,
    };

    final nextTodos = List<Map<String, dynamic>>.from(state.appState.todos)
      ..[idx] = updated;
    var nextState = state.appState.copyWith(todos: nextTodos);

    RoadmapStage? unlockedStage;
    var xpGained = 0;

    if (!alreadyRewarded) {
      xpGained = 15;
      final historyEntry = <String, dynamic>{
        'type': 'task',
        'title': existing['title'] ?? 'Task',
        'date': today,
        'time': _nowTimeLabel(),
        'xp': 15,
        'minutes': (existing['duration'] as num?)?.toInt() ?? 25,
        'goalId': existing['goalId'],
        if (existing['milestoneType'] != null)
          'milestoneType': existing['milestoneType'],
      };
      nextState = nextState.copyWith(
        xp: nextState.xp + 15,
        history: [historyEntry, ...nextState.history],
      );

      final progressResult = _applyGoalProgress(
        nextState,
        amount: 15,
        goalId: existing['goalId']?.toString(),
        milestoneType: existing['milestoneType']?.toString(),
      );
      nextState = progressResult.$1;
      unlockedStage = progressResult.$2;

      final dailyReward = _applyDailyActivityReward(nextState);
      nextState = dailyReward.$1;
      xpGained += dailyReward.$2;
    }

    await _notifications.cancelNotification(_notificationIdForItem(id));
    await _persistState(nextState);
    return CompletionFeedback(
      xpEarned: xpGained,
      unlockedStage: unlockedStage,
    );
  }

  Future<void> deleteTodo(String id) async {
    final nextTodos =
        state.appState.todos.where((t) => t['id']?.toString() != id).toList();
    await _notifications.cancelNotification(_notificationIdForItem(id));
    await _persistState(state.appState.copyWith(todos: nextTodos));
  }

  Future<NotificationScheduleResult> scheduleTodoReminder(String id) async {
    final idx = state.appState.todos.indexWhere((t) => t['id']?.toString() == id);
    if (idx == -1) {
      return const NotificationScheduleResult(scheduled: false);
    }
    final updated = <String, dynamic>{
      ...state.appState.todos[idx],
      'reminder': true,
    };
    final nextTodos = List<Map<String, dynamic>>.from(state.appState.todos)
      ..[idx] = updated;
    await _persistState(state.appState.copyWith(todos: nextTodos));
    return _scheduleItemNotification(updated, kind: 'todo');
  }

  Future<NotificationScheduleResult> schedulePracticeReminder(String id) async {
    final idx =
        state.appState.practices.indexWhere((p) => p['id']?.toString() == id);
    if (idx == -1) {
      return const NotificationScheduleResult(scheduled: false);
    }
    final updated = <String, dynamic>{
      ...state.appState.practices[idx],
      'reminder': true,
    };
    final nextPractices =
        List<Map<String, dynamic>>.from(state.appState.practices)
          ..[idx] = updated;
    await _persistState(state.appState.copyWith(practices: nextPractices));
    return _scheduleItemNotification(updated, kind: 'practice');
  }

  Future<NotificationScheduleResult> _scheduleItemNotification(
    Map<String, dynamic> item, {
    required String kind,
  }) async {
    final dateStr = (item['date'] ?? FocusPathAppState.todayKey()).toString();
    final timeStr = (item['time'] ?? '').toString().trim();
    final id = (item['id'] ?? '').toString();
    final title = (item['title'] ?? 'FocusPath reminder').toString();

    final parsedDate = DateTime.tryParse(dateStr) ?? DateTime.now();
    int hour = 9;
    int minute = 0;
    if (timeStr.contains(':')) {
      final parts = timeStr.split(':');
      hour = int.tryParse(parts[0]) ?? 9;
      minute = int.tryParse(parts[1]) ?? 0;
    }
    var scheduledAt = DateTime(
      parsedDate.year,
      parsedDate.month,
      parsedDate.day,
      hour,
      minute,
    );
    if (!scheduledAt.isAfter(DateTime.now())) {
      scheduledAt = DateTime.now().add(const Duration(minutes: 1));
    }

    return _notifications.scheduleItemReminder(
      id: _notificationIdForItem(id),
      scheduledAt: scheduledAt,
      title: kind == 'practice'
          ? 'FocusPath practice reminder'
          : 'FocusPath task reminder',
      body: title,
      payload: '$kind:$id',
      requestPermission: true,
    );
  }

  // =========================================================================
  // PRACTICE SESSIONS (FULL CRUD, CHECKBOXES, XP, MILESTONE PROGRESS)
  // =========================================================================

  Future<Map<String, dynamic>> createPractice({
    required String title,
    String priority = 'medium',
    String? date,
    String time = '',
    int duration = 25,
    String cadence = 'daily',
    String plan = '',
    String? goalId,
    String? milestoneType,
    String? milestoneTitle,
  }) async {
    final today = FocusPathAppState.todayKey();
    final resolvedDate = (date != null && date.isNotEmpty) ? date : today;
    final session = <String, dynamic>{
      'id': _makeId('p'),
      'title': title.trim(),
      'priority': const ['high', 'medium', 'low'].contains(priority)
          ? priority
          : 'medium',
      'date': resolvedDate,
      'time': time.trim(),
      'duration': duration,
      'cadence': cadence,
      'plan': plan.trim(),
      'done': false,
      'createdAt': today,
      'goalId': goalId ?? state.appState.activeGoal?.id,
      'milestoneType': ?milestoneType,
      'milestoneTitle': ?milestoneTitle,
    };

    await _persistState(
      state.appState.copyWith(practices: [session, ...state.appState.practices]),
    );
    return session;
  }

  Future<void> updatePractice({
    required String id,
    required String title,
    required String priority,
    required String date,
    required String time,
    required int duration,
    required String cadence,
    required String plan,
    String? goalId,
  }) async {
    final trimmedTitle = title.trim();
    if (id.isEmpty || trimmedTitle.isEmpty) return;

    final safePriority = const ['high', 'medium', 'low'].contains(priority)
        ? priority
        : 'medium';
    final safeDuration = duration.clamp(5, 180);
    final safeDate =
        date.trim().isNotEmpty ? date.trim() : FocusPathAppState.todayKey();
    final safeTime = time.trim();

    Map<String, dynamic>? updatedItem;
    final updated = state.appState.practices.map((item) {
      if (item['id']?.toString() != id) return item;
      final copy = Map<String, dynamic>.from(item);
      final isDone = copy['done'] == true;
      copy['title'] = trimmedTitle;
      copy['priority'] = safePriority;
      copy['date'] = safeDate;
      copy['time'] = safeTime;
      copy['duration'] = safeDuration;
      copy['cadence'] = cadence.trim().isNotEmpty ? cadence.trim() : 'daily';
      copy['plan'] = plan.trim();
      copy['goalId'] = goalId;
      // Strictly preserve completion state & XP reward flags on completed sessions.
      if (isDone) {
        copy['done'] = true;
        copy['reminder'] = false;
      }
      updatedItem = copy;
      return copy;
    }).toList();

    if (updatedItem == null) return;
    await _persistState(state.appState.copyWith(practices: updated));

    final isDone = updatedItem!['done'] == true;
    final hasReminder = updatedItem!['reminder'] == true;
    if (isDone) {
      await _notifications.cancelNotification(_notificationIdForItem(id));
    } else if (hasReminder) {
      unawaited(_scheduleItemNotification(updatedItem!, kind: 'practice'));
    }
  }

  /// Toggles a Practice session checkbox / completion state (+10 XP on first completion).
  Future<CompletionFeedback?> togglePractice(String id, bool done) async {
    final idx =
        state.appState.practices.indexWhere((p) => p['id']?.toString() == id);
    if (idx == -1) return null;

    final existing = state.appState.practices[idx];
    if (!done) {
      final updated = <String, dynamic>{
        ...existing,
        'done': false,
        'completedAt': null,
      };
      final next = List<Map<String, dynamic>>.from(state.appState.practices)
        ..[idx] = updated;
      await _persistState(state.appState.copyWith(practices: next));
      return null;
    }

    if (existing['done'] == true) return null;

    final alreadyRewarded = existing['xpAwarded'] == true;
    final today = FocusPathAppState.todayKey();
    final updated = <String, dynamic>{
      ...existing,
      'done': true,
      'completedAt': today,
      'xpAwarded': true,
      'goalProgressRecorded': true,
    };

    final next = List<Map<String, dynamic>>.from(state.appState.practices)
      ..[idx] = updated;
    var nextState = state.appState.copyWith(practices: next);

    RoadmapStage? unlockedStage;
    var xpGained = 0;

    if (!alreadyRewarded) {
      xpGained = 10;
      final historyEntry = <String, dynamic>{
        'type': 'practice',
        'title': existing['title'] ?? 'Practice session',
        'date': today,
        'time': _nowTimeLabel(),
        'xp': 10,
        'minutes': (existing['duration'] as num?)?.toInt() ?? 25,
        'goalId': existing['goalId'],
        if (existing['milestoneType'] != null)
          'milestoneType': existing['milestoneType'],
      };
      nextState = nextState.copyWith(
        xp: nextState.xp + 10,
        history: [historyEntry, ...nextState.history],
      );

      final progressResult = _applyGoalProgress(
        nextState,
        amount: 10,
        goalId: existing['goalId']?.toString(),
        milestoneType: existing['milestoneType']?.toString(),
      );
      nextState = progressResult.$1;
      unlockedStage = progressResult.$2;

      final dailyReward = _applyDailyActivityReward(nextState);
      nextState = dailyReward.$1;
      xpGained += dailyReward.$2;
    }

    await _persistState(nextState);
    return CompletionFeedback(
      xpEarned: xpGained,
      unlockedStage: unlockedStage,
    );
  }

  Future<void> deletePractice(String id) async {
    final next = state.appState.practices
        .where((p) => p['id']?.toString() != id)
        .toList();
    await _notifications.cancelNotification(_notificationIdForItem(id));
    await _persistState(state.appState.copyWith(practices: next));
  }

  // =========================================================================
  // DAILY PLAN, HABITS, FOCUS SHIELD & WEEKLY REVIEW
  // =========================================================================

  Future<String?> addDailyTask(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return 'Write a task first.';
    if (state.appState.daily.tasks.length >= 3) {
      return 'Your daily top 3 stays focused. Add more tasks in the To-Do tab.';
    }
    final nextTasks = [
      ...state.appState.daily.tasks,
      DailyTaskItem(text: trimmed, done: false),
    ];
    await _persistState(
      state.appState.copyWith(
        daily: state.appState.daily.copyWith(tasks: nextTasks),
      ),
    );
    return null;
  }

  Future<void> toggleDailyTask(int index, bool done) async {
    final tasks = List<DailyTaskItem>.from(state.appState.daily.tasks);
    if (index < 0 || index >= tasks.length) return;
    tasks[index] = tasks[index].copyWith(done: done);

    var nextState = state.appState.copyWith(
      daily: state.appState.daily.copyWith(tasks: tasks),
    );
    if (done) {
      nextState = _applyDailyActivityReward(nextState).$1;
    }
    await _persistState(nextState);
  }

  Future<void> removeDailyTask(int index) async {
    final tasks = List<DailyTaskItem>.from(state.appState.daily.tasks);
    if (index < 0 || index >= tasks.length) return;
    tasks.removeAt(index);
    await _persistState(
      state.appState.copyWith(
        daily: state.appState.daily.copyWith(tasks: tasks),
      ),
    );
  }

  Future<void> updateDailySettings({
    int? blockTime,
    String? energy,
    String? blockNote,
    String? sound,
  }) async {
    await _persistState(
      state.appState.copyWith(
        minutesTarget: blockTime ?? state.appState.minutesTarget,
        sound: sound ?? state.appState.sound,
        daily: state.appState.daily.copyWith(
          blockTime: blockTime,
          energy: energy,
          blockNote: blockNote,
        ),
      ),
    );
  }

  Future<void> toggleHabit(String key, bool value) async {
    final updated = Map<String, bool>.from(state.appState.habits)
      ..[key] = value;
    await _persistState(state.appState.copyWith(habits: updated));
  }

  Future<void> toggleShieldChecklist(String key, bool value) async {
    final updated = Map<String, bool>.from(state.appState.shield)
      ..[key] = value;
    await _persistState(state.appState.copyWith(shield: updated));
  }

  Future<void> recordFocusPause() async {
    final hourKey = '${DateTime.now().hour}';
    final updatedPauseByHour = Map<String, int>.from(state.appState.pauseByHour)
      ..[hourKey] = (state.appState.pauseByHour[hourKey] ?? 0) + 1;

    await _persistState(
      state.appState.copyWith(
        pauseCount: state.appState.pauseCount + 1,
        pauseByHour: updatedPauseByHour,
      ),
    );
  }

  /// Logs an early exit / abandoned Focus Shield session WITHOUT awarding XP,
  /// incrementing `focusSessions`, or completing any linked task/practice.
  Future<void> recordFocusEarlyExit({
    required String title,
    required int plannedMinutes,
    required int elapsedSeconds,
    bool strictLockEnabled = false,
    bool lockBrokenEarly = false,
    String? linkedItemId,
    String? linkedItemType,
  }) async {
    final today = FocusPathAppState.todayKey();
    final hourKey = '${DateTime.now().hour}';
    final updatedPauseByHour = Map<String, int>.from(state.appState.pauseByHour)
      ..[hourKey] = (state.appState.pauseByHour[hourKey] ?? 0) + 1;

    final entry = <String, dynamic>{
      'type': 'focus_abandoned',
      'title': title,
      'date': today,
      'time': _nowTimeLabel(),
      'xp': 0,
      'completed': false,
      'abandoned': true,
      'minutes': (elapsedSeconds / 60).floor(),
      'plannedMinutes': plannedMinutes,
      'strictLockEnabled': strictLockEnabled,
      'lockBrokenEarly': lockBrokenEarly,
      'taskId': ?linkedItemId,
      'linkedItemType': ?linkedItemType,
      if (state.appState.activeGoal != null)
        'goalId': state.appState.activeGoal!.id,
    };

    await _persistState(
      state.appState.copyWith(
        pauseCount: state.appState.pauseCount + 1,
        pauseByHour: updatedPauseByHour,
        history: [entry, ...state.appState.history],
      ),
    );
  }

  Future<CompletionFeedback> completeFocusSession({
    required String title,
    required int durationMinutes,
    required bool interrupted,
    bool strictLockEnabled = false,
    bool lockBrokenEarly = false,
    String? linkedItemId,
    String? linkedItemType,
  }) async {
    final today = FocusPathAppState.todayKey();
    final hourKey = '${DateTime.now().hour}';
    final sessionXp = interrupted ? 5 : 10;

    final updatedFocusByHour = Map<String, int>.from(state.appState.focusByHour)
      ..[hourKey] = (state.appState.focusByHour[hourKey] ?? 0) + 1;

    final historyEntry = <String, dynamic>{
      'type': linkedItemType ?? 'focus',
      'title': title,
      'date': today,
      'time': _nowTimeLabel(),
      'xp': sessionXp,
      'minutes': durationMinutes,
      'strictLockEnabled': strictLockEnabled,
      'lockBrokenEarly': lockBrokenEarly,
      'taskId': ?linkedItemId,
      if (state.appState.activeGoal != null)
        'goalId': state.appState.activeGoal!.id,
    };

    var nextState = state.appState.copyWith(
      focusSessions: state.appState.focusSessions + 1,
      xp: state.appState.xp + sessionXp,
      focusByHour: updatedFocusByHour,
      history: [historyEntry, ...state.appState.history],
    );

    final dailyReward = _applyDailyActivityReward(nextState);
    nextState = dailyReward.$1;
    var totalXp = sessionXp + dailyReward.$2;

    final progressRes = _applyGoalProgress(
      nextState,
      amount: sessionXp,
      goalId: state.appState.activeGoal?.id,
    );
    nextState = progressRes.$1;
    RoadmapStage? unlockedStage = progressRes.$2;

    await _persistState(nextState);

    if (linkedItemId != null && linkedItemType == 'task') {
      final todoFeedback = await toggleTodo(linkedItemId, true);
      if (todoFeedback != null) {
        totalXp += todoFeedback.xpEarned;
        unlockedStage ??= todoFeedback.unlockedStage;
      }
    } else if (linkedItemId != null && linkedItemType == 'practice') {
      final practiceFeedback = await togglePractice(linkedItemId, true);
      if (practiceFeedback != null) {
        totalXp += practiceFeedback.xpEarned;
        unlockedStage ??= practiceFeedback.unlockedStage;
      }
    }

    return CompletionFeedback(
      xpEarned: totalXp,
      unlockedStage: unlockedStage,
    );
  }

  Future<void> saveWeeklyReview({
    required String wins,
    required String blocks,
    required String energy,
    required String next,
    required String restPlan,
  }) async {
    await _persistState(
      state.appState.copyWith(
        review: WeeklyReviewState(
          wins: wins.trim(),
          blocks: blocks.trim(),
          energy: energy.trim(),
          next: next.trim(),
          restPlan: restPlan.trim(),
          savedAt: FocusPathAppState.todayKey(),
        ),
      ),
    );
  }

  // =========================================================================
  // PROFILE & CO-OP SHARED GOALS SYNC
  // =========================================================================

  Future<void> updateProfile({
    String? handle,
    String? bio,
    String? avatar,
    CustomAvatarConfig? customAvatar,
    bool clearCustomAvatar = false,
    int? minutesTarget,
  }) async {
    final cleanedHandle = handle?.trim().replaceFirst(RegExp(r'^@+'), '');
    // Always retain a valid web-safe preset symbol in `avatar` so FocusPath Web never breaks.
    final normalizedAvatar = avatar != null
        ? FocusPathAvatar.normalizeForStorage(avatar)
        : FocusPathAvatar.normalizeForStorage(state.appState.profile.avatar);
    final nextProfile = state.appState.profile.copyWith(
      handle: cleanedHandle ?? state.appState.profile.handle,
      bio: bio?.trim() ?? state.appState.profile.bio,
      avatar: normalizedAvatar,
      customAvatar: customAvatar,
      clearCustomAvatar: clearCustomAvatar,
    );

    final nextAccount = (cleanedHandle != null && state.account != null)
        ? state.account!.copyWith(username: cleanedHandle)
        : state.account;

    if (nextAccount != null) {
      await _tokenStorage.saveAccount(nextAccount);
    }

    state = state.copyWith(account: nextAccount);
    await _persistState(
      state.appState.copyWith(
        profile: nextProfile,
        minutesTarget: minutesTarget ?? state.appState.minutesTarget,
      ),
    );
  }

  Future<bool> syncSharedGoalsFromPartnerships(
    List<PartnerInvitation> partnerships,
  ) async {
    final currentUserId = state.account?.userId;
    if (currentUserId == null || currentUserId.isEmpty || state.isGuest) {
      return false;
    }

    final goals = List<GoalSummary>.from(state.appState.goals);
    var changed = false;

    for (final p in partnerships) {
      if (p.status != 'accepted' || p.id.isEmpty) continue;
      final isSender = p.senderId == currentUserId;
      if (!isSender && p.receiverId != currentUserId) continue;

      var idx = goals.indexWhere((g) => g.partnershipId == p.id);
      if (idx == -1 && isSender) {
        idx = goals.indexWhere((g) => g.id == p.goalId);
      }

      final partnerInfo = SharedPartnerInfo(
        id: isSender ? p.receiverId : p.senderId,
        name: isSender
            ? (p.receiverName.isNotEmpty ? p.receiverName : p.partner.displayName)
            : (p.senderName.isNotEmpty ? p.senderName : p.partner.displayName),
        username: isSender
            ? (p.receiverUsername.isNotEmpty
                ? p.receiverUsername
                : p.partner.username)
            : (p.senderUsername.isNotEmpty
                ? p.senderUsername
                : p.partner.username),
        avatar: FocusPathAvatar.normalizeForStorage(p.partner.avatar),
      );

      if (idx == -1) {
        final title = p.goalTitle.isNotEmpty ? p.goalTitle : 'Shared learning goal';
        final desc = p.goalDescription;
        final shortDesc = desc.isNotEmpty
            ? desc
            : 'Make a first focused step toward $title.';
        final midDesc = 'Build consistent progress toward $title.';
        final longDesc = 'Reach the shared goal: $title.';

        goals.insert(
          0,
          GoalSummary(
            id: 'shared-${p.id}',
            title: title,
            why: desc,
            category: 'Shared Goal',
            shortMilestone: shortDesc,
            midMilestone: midDesc,
            longMilestone: longDesc,
            createdAt: FocusPathAppState.todayKey(),
            isShared: true,
            partnershipId: p.id,
            sharedWith: partnerInfo,
            sharedWeeklyXp: p.sharedWeeklyXp,
            partnerXp: p.partnerXp,
            partnerStreak: p.partnerStreak,
            roadmapNeedsGeneration: false,
            roadmap: GoalRoadmapData(
              shortMilestones: [
                RoadmapMilestoneItem(title: 'Short-term', description: shortDesc),
              ],
              midMilestone: RoadmapMilestoneItem(
                title: 'Mid-term',
                description: midDesc,
              ),
              longMilestone: RoadmapMilestoneItem(
                title: 'Long-term',
                description: longDesc,
              ),
            ),
          ),
        );
        changed = true;
      } else {
        final existing = goals[idx];
        final updated = existing.copyWith(
          category: 'Shared Goal',
          isShared: true,
          partnershipId: p.id,
          sharedWith: partnerInfo,
          sharedWeeklyXp: p.sharedWeeklyXp,
          partnerXp: p.partnerXp,
          partnerStreak: p.partnerStreak,
        );
        if (updated.isShared != existing.isShared ||
            updated.partnershipId != existing.partnershipId ||
            updated.sharedWeeklyXp != existing.sharedWeeklyXp ||
            updated.partnerXp != existing.partnerXp ||
            updated.partnerStreak != existing.partnerStreak ||
            updated.sharedWith?.username != existing.sharedWith?.username) {
          goals[idx] = updated;
          changed = true;
        }
      }
    }

    if (changed) {
      await _persistState(state.appState.copyWith(goals: goals));
    }
    return changed;
  }

  // =========================================================================
  // INTERNAL PROGRESSION & SYNC HELPERS (MIRRORING Frontend/app.js)
  // =========================================================================

  (FocusPathAppState, int) _applyDailyActivityReward(
    FocusPathAppState current,
  ) {
    final today = FocusPathAppState.todayKey();
    final updatedDays = <String>{...current.activeDays, today}.toList();
    if (current.lastRewardDate == today) {
      return (current.copyWith(activeDays: updatedDays), 0);
    }

    var nextStreak = 1;
    final lastReward = current.lastRewardDate;
    if (lastReward != null && lastReward.isNotEmpty) {
      final prev = DateTime.tryParse('${lastReward}T12:00:00');
      final cur = DateTime.tryParse('${today}T12:00:00');
      if (prev != null && cur != null && cur.difference(prev).inDays == 1) {
        nextStreak = current.streak + 1;
      }
    }

    return (
      current.copyWith(
        activeDays: updatedDays,
        streak: nextStreak,
        lastRewardDate: today,
        lastDone: today,
        xp: current.xp + 5,
      ),
      5,
    );
  }

  (FocusPathAppState, RoadmapStage?) _applyGoalProgress(
    FocusPathAppState current, {
    required int amount,
    String? goalId,
    String? milestoneType,
  }) {
    if (current.goals.isEmpty) return (current, null);
    final targetId = goalId ?? current.activeGoalId ?? current.goals.first.id;
    var idx = current.goals.indexWhere((g) => g.id == targetId);
    if (idx == -1) idx = 0;

    final goal = current.goals[idx];
    final prevShort = goal.shortProgress;
    final prevMid = goal.midProgress;
    var shortP = goal.shortProgress;
    var midP = goal.midProgress;
    var longP = goal.longProgress;

    if (milestoneType == 'short') {
      shortP = (shortP + 12).clamp(0.0, 100.0);
    } else if (milestoneType == 'mid') {
      if (shortP < 100) {
        shortP = (shortP + 12).clamp(0.0, 100.0);
      } else {
        midP = (midP + 5).clamp(0.0, 100.0);
        longP = (longP + 0.625).clamp(0.0, 100.0);
      }
    } else if (milestoneType == 'long') {
      if (midP >= 40) {
        longP = (longP + 0.625).clamp(0.0, 100.0);
      }
    } else if (shortP < 100) {
      shortP = (shortP + 12).clamp(0.0, 100.0);
    } else {
      midP = (midP + 5).clamp(0.0, 100.0);
      longP = (longP + 0.625).clamp(0.0, 100.0);
    }

    int? newlyUnlockedIndex;
    if (prevShort < 100 && shortP >= 100) {
      newlyUnlockedIndex = 2;
    } else if (prevMid < 40 && midP >= 40) {
      newlyUnlockedIndex = 3;
    } else if (prevMid < 50 && midP >= 50) {
      newlyUnlockedIndex = 4;
    } else if (prevMid < 60 && midP >= 60) {
      newlyUnlockedIndex = 6;
    }

    final allDone = shortP >= 100 && midP >= 100 && longP >= 100;
    final updatedGoal = goal.copyWith(
      goalXp: goal.goalXp + amount,
      shortProgress: shortP,
      midProgress: midP,
      longProgress: longP,
      progress: longP,
      status: allDone ? 'done' : goal.status,
      completedStages: allDone
          ? const [0, 1, 2, 3, 4, 5, 6]
          : goal.completedStages,
    );

    final updatedGoals = List<GoalSummary>.from(current.goals)
      ..[idx] = updatedGoal;

    return (
      current.copyWith(
        goals: updatedGoals,
        completedStages: updatedGoal.id == current.activeGoalId
            ? updatedGoal.completedStages
            : current.completedStages,
      ),
      newlyUnlockedIndex != null ? RoadmapStage.all[newlyUnlockedIndex] : null,
    );
  }

  Future<void> _persistState(FocusPathAppState nextState) async {
    state = state.copyWith(appState: nextState);

    unawaited(syncSmartDailyStreakReminder());
    unawaited(syncHomeWidgets());

    final account = state.account;
    if (account == null) return;

    if (account.isGuest) {
      await _localStorage.saveGuestState(nextState);
      return;
    }

    if (account.userId != null) {
      await _localStorage.saveAccountCache(account.userId!, nextState);
    }

    if (!account.isAuthenticated) return;

    final accountUserId = account.userId;
    _syncQueue = _syncQueue.catchError((_) {}).then((_) async {
      if (state.account?.userId != accountUserId ||
          state.status != AuthStatus.authenticated) {
        return;
      }
      state = state.copyWith(isSyncingState: true);
      try {
        await _stateRepository.saveRemoteState(nextState);
      } catch (_) {
        // Offline cache already saved above; swallow transient failure gracefully.
      } finally {
        if (state.account?.userId == accountUserId) {
          state = state.copyWith(isSyncingState: false);
        }
      }
    });
  }

  Future<void> _enterAuthenticatedAccount(
    AuthAccount account, {
    bool isBrandNewAccount = false,
  }) async {
    final cached = account.userId != null
        ? await _localStorage.loadAccountCache(account.userId!)
        : null;

    final initialCleanState = _resolveAuthenticatedState(
      account: account,
      remote: null,
      cached: isBrandNewAccount ? null : cached,
    );

    if (account.userId != null) {
      await _localStorage.saveAccountCache(account.userId!, initialCleanState);
    }

    state = state.copyWith(
      status: AuthStatus.authenticated,
      account: account,
      appState: initialCleanState,
      isBusy: false,
      isSyncingState: true,
      clearError: true,
      clearInfo: true,
    );
    unawaited(syncHomeWidgets());

    try {
      final remote = await _stateRepository.fetchRemoteState();
      final hydrated = _resolveAuthenticatedState(
        account: account,
        remote: remote,
        cached: initialCleanState,
      );

      if (account.userId != null) {
        await _localStorage.saveAccountCache(account.userId!, hydrated);
      }

      if (remote == null) {
        await _stateRepository.saveRemoteState(hydrated);
      }

      if (state.account?.userId == account.userId &&
          state.status == AuthStatus.authenticated) {
        state = state.copyWith(
          appState: hydrated,
          isSyncingState: false,
        );
        unawaited(syncHomeWidgets());
      }
    } catch (_) {
      if (state.account?.userId == account.userId &&
          state.status == AuthStatus.authenticated) {
        state = state.copyWith(isSyncingState: false);
      }
    }
  }

  FocusPathAppState _resolveAuthenticatedState({
    required AuthAccount account,
    required FocusPathAppState? remote,
    required FocusPathAppState? cached,
  }) {
    final base = remote ??
        cached ??
        FocusPathAppState.empty(
          name: account.name,
          email: account.email,
          handle: account.username,
        );

    final mergedProfile = base.profile.copyWith(
      name: base.profile.name.isNotEmpty ? base.profile.name : account.name,
      email: base.profile.email.isNotEmpty ? base.profile.email : account.email,
      handle: base.profile.handle.isNotEmpty
          ? base.profile.handle
          : account.username,
    );

    return base.copyWith(profile: mergedProfile);
  }
}
