import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/services/focus_shield_lock_service.dart';
import '../../../core/services/local_state_storage.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/services/secure_token_storage.dart';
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
  final _random = Random();

  @override
  AuthSessionState build() {
    Future.microtask(restoreSession);
    return AuthSessionState.initial();
  }

  SecureTokenStorage get _tokenStorage => ref.read(secureTokenStorageProvider);
  LocalStateStorage get _localStorage => ref.read(localStateStorageProvider);
  AuthRepository get _authRepository => ref.read(authRepositoryProvider);
  AppStateRepository get _stateRepository =>
      ref.read(appStateRepositoryProvider);
  AiRepository get _aiRepository => ref.read(aiRepositoryProvider);

  String _makeId(String prefix) {
    final ts = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
    final rand = _random.nextInt(1 << 20).toRadixString(36);
    return '$prefix$ts$rand';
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
        errorMessage: error.message,
      );
    } catch (_) {
      state = state.copyWith(
        isBusy: false,
        errorMessage: 'Could not sign in right now. Please try again.',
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
        errorMessage: error.message,
      );
      return false;
    } catch (_) {
      state = state.copyWith(
        isBusy: false,
        errorMessage:
            'Could not create your account right now. Please try again.',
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
    } on ApiException catch (error) {
      state = state.copyWith(
        isSyncingState: false,
        infoMessage:
            'Showing cached data (${error.message}). Pull to retry sync.',
      );
    } catch (_) {
      state = state.copyWith(isSyncingState: false);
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
      } on ApiException catch (error) {
        signOutNote = 'Signed out on this device (${error.message}).';
      } catch (_) {
        signOutNote = 'Signed out on this device.';
      }
    }

    await _tokenStorage.clear();
    state = AuthSessionState(
      status: AuthStatus.unauthenticated,
      appState: FocusPathAppState.empty(),
      infoMessage: signOutNote ?? 'You have signed out.',
    );
  }

  void clearMessages() {
    state = state.copyWith(clearError: true, clearInfo: true);
  }

  // =========================================================================
  // PHASE 2 INTERACTIVE MUTATIONS (LIVE SYNC FOR AUTH, LOCAL-ONLY FOR GUEST)
  // =========================================================================

  /// Creates a new goal immediately, syncs to storage/backend, and triggers
  /// Gemini AI roadmap generation via `POST /api/ai/roadmap`.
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

  /// Calls `POST /api/ai/roadmap` for the specified goal and persists the
  /// returned goal-specific short/mid/long milestones, tasks, and quote.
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

  /// Updates editable goal properties (`targetDate`, `status`, `nextStep`).
  /// Returns an error message if attempting to mark `done` before milestones hit 100%.
  Future<String?> updateGoal(
    String goalId, {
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

    final updatedGoals = state.appState.goals.map((g) {
      if (g.id != goalId) return g;
      return g.copyWith(
        targetDate: targetDate ?? g.targetDate,
        status: status ?? g.status,
        nextStep: nextStep ?? g.nextStep,
      );
    }).toList();

    await _persistState(state.appState.copyWith(goals: updatedGoals));
    return null;
  }

  /// Appends a dated progress note to the goal's journal and syncs.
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

  /// Deletes a goal and selects the next remaining goal as active if needed.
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

  /// Switches the active goal used by Home & Roadmap views.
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

  /// Saves a stage reflection note and syncs.
  Future<void> saveStageNote(int stageIndex, String note) async {
    final updatedNotes = Map<String, String>.from(state.appState.stageNotes)
      ..['$stageIndex'] = note;
    await _persistState(state.appState.copyWith(stageNotes: updatedNotes));
  }

  /// Toggles an individual mini-mission checklist step inside a Roadmap stage.
  Future<void> toggleStageStepCheck(
    int stageIndex,
    int stepIndex,
    bool checked,
  ) async {
    final updatedChecks = Map<String, bool>.from(state.appState.stepChecks)
      ..['$stageIndex-$stepIndex'] = checked;
    await _persistState(state.appState.copyWith(stepChecks: updatedChecks));
  }

  /// Completes a 7-stage roadmap lesson (+20 XP, streak, activeDays) and
  /// returns the next unlocked [RoadmapStage] if one is available.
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
    final now = DateTime.now();
    final timeStr =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    final historyEntry = <String, dynamic>{
      'type': 'stage',
      'title': stage.title,
      'date': today,
      'time': timeStr,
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

  /// Adds an AI milestone suggestion directly into `todos` or `practices`.
  Future<void> addMilestoneSuggestion({
    required String goalId,
    required String milestoneType,
    required String milestoneTitle,
    required String kind,
    required MilestoneActionSuggestion suggestion,
  }) async {
    final today = FocusPathAppState.todayKey();
    final common = <String, dynamic>{
      'id': _makeId('x'),
      'title': suggestion.title,
      'priority': suggestion.priority,
      'duration': suggestion.duration,
      'done': false,
      'date': today,
      'time': '',
      'createdAt': today,
      'goalId': goalId,
      'milestoneType': milestoneType,
      'milestoneTitle': milestoneTitle,
    };

    if (kind == 'task') {
      final task = <String, dynamic>{
        ...common,
        'notes': suggestion.description,
        'reminder': false,
        'reminded': false,
      };
      await _persistState(
        state.appState.copyWith(todos: [task, ...state.appState.todos]),
      );
    } else {
      final practice = <String, dynamic>{
        ...common,
        'plan': suggestion.description,
        'cadence': 'daily',
      };
      await _persistState(
        state.appState.copyWith(
          practices: [practice, ...state.appState.practices],
        ),
      );
    }
  }

  /// Updates user profile metadata (username/handle, bio, avatar, daily target).
  Future<void> updateProfile({
    String? handle,
    String? bio,
    String? avatar,
    int? minutesTarget,
  }) async {
    final cleanedHandle = handle?.trim().replaceFirst(RegExp(r'^@+'), '');
    final nextProfile = state.appState.profile.copyWith(
      handle: cleanedHandle ?? state.appState.profile.handle,
      bio: bio?.trim() ?? state.appState.profile.bio,
      avatar: avatar ?? state.appState.profile.avatar,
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

  /// Mirrors `syncSharedGoals(partnerships)` from `Frontend/app.js`:
  /// ensures every accepted Co-Op Study Partnership appears in `goals` under
  /// `category: "Shared Goal"` with up-to-date shared weekly XP & partner streak.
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

  /// Writes updated state immediately to UI + local storage, and for
  /// authenticated accounts enqueues an atomic `PUT /api/state` cloud sync.
  Future<void> _persistState(FocusPathAppState nextState) async {
    state = state.copyWith(appState: nextState);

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

    // Hydrate from Vercel GET /api/state. Brand-new accounts return null and stay empty.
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
      }
    } catch (_) {
      if (state.account?.userId == account.userId &&
          state.status == AuthStatus.authenticated) {
        state = state.copyWith(isSyncingState: false);
      }
    }
  }

  /// Ensures authenticated accounts always hydrate with real remote data or a
  /// clean empty state (`0` goals, `0` XP, `0` streak) — never guest demo data.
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
