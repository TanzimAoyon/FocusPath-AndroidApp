import 'dart:async';
import 'dart:math' as math;

import 'package:add_2_calendar/add_2_calendar.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:focuspath_android_app/app.dart';
import 'package:focuspath_android_app/core/network/api_client.dart';
import 'package:focuspath_android_app/core/network/api_exception.dart';
import 'package:focuspath_android_app/core/services/ambient_audio_service.dart';
import 'package:focuspath_android_app/core/services/app_settings_controller.dart';
import 'package:focuspath_android_app/core/services/calendar_export_service.dart';
import 'package:focuspath_android_app/core/services/focus_shield_lock_service.dart';
import 'package:focuspath_android_app/core/services/home_widget_sync_service.dart';
import 'package:focuspath_android_app/core/services/notification_service.dart';
import 'package:focuspath_android_app/core/services/secure_token_storage.dart';
import 'package:focuspath_android_app/core/services/sound_effects_service.dart';
import 'package:focuspath_android_app/core/theme/focuspath_theme.dart';
import 'package:focuspath_android_app/core/widgets/custom_avatar_model.dart';
import 'package:focuspath_android_app/core/widgets/custom_avatar_painter.dart';
import 'package:focuspath_android_app/core/widgets/focus_celebration_sheet.dart';
import 'package:focuspath_android_app/core/widgets/focus_mascot_widget.dart';
import 'package:focuspath_android_app/core/widgets/focuspath_avatar.dart';
import 'package:focuspath_android_app/features/auth/data/auth_repository.dart';
import 'package:focuspath_android_app/features/auth/domain/auth_account.dart';
import 'package:focuspath_android_app/features/auth/presentation/auth_controller.dart';
import 'package:focuspath_android_app/features/coaching/domain/focus_coaching_engine.dart';
import 'package:focuspath_android_app/features/daily/presentation/daily_plan_screen.dart';
import 'package:focuspath_android_app/features/focus_shield/presentation/focus_shield_screen.dart';
import 'package:focuspath_android_app/features/goals/data/ai_repository.dart';
import 'package:focuspath_android_app/features/goals/presentation/goals_screen.dart';
import 'package:focuspath_android_app/features/goals/presentation/widgets/milestone_action_sheet.dart';
import 'package:focuspath_android_app/features/home/presentation/home_screen.dart';
import 'package:focuspath_android_app/features/home/presentation/widgets/shared_goal_buddy_banner.dart';
import 'package:focuspath_android_app/features/partners/data/partner_repository.dart';
import 'package:focuspath_android_app/features/partners/presentation/partner_controller.dart';
import 'package:focuspath_android_app/features/partners/presentation/widgets/partner_invite_sheet.dart';
import 'package:focuspath_android_app/features/practice/presentation/practice_screen.dart';
import 'package:focuspath_android_app/features/profile/domain/progression_badges.dart';
import 'package:focuspath_android_app/features/profile/presentation/profile_screen.dart';
import 'package:focuspath_android_app/features/profile/presentation/widgets/activity_bar_chart.dart';
import 'package:focuspath_android_app/features/review/presentation/weekly_review_screen.dart';
import 'package:focuspath_android_app/features/roadmap/presentation/roadmap_screen.dart';
import 'package:focuspath_android_app/features/roadmap/presentation/stage_lesson_screen.dart';
import 'package:focuspath_android_app/features/settings/presentation/settings_screen.dart';
import 'package:focuspath_android_app/features/shell/presentation/main_shell_screen.dart';
import 'package:focuspath_android_app/features/splash/presentation/splash_screen.dart';
import 'package:focuspath_android_app/features/state/data/app_state_repository.dart';
import 'package:focuspath_android_app/features/state/domain/app_state_model.dart';
import 'package:focuspath_android_app/features/state/domain/partner_models.dart';
import 'package:focuspath_android_app/features/todos/presentation/todos_screen.dart';

// ---------------------------------------------------------------------------
// Test Doubles
// ---------------------------------------------------------------------------

class _QaTokenStorage extends SecureTokenStorage {
  AuthAccount? _account;
  String? _access;
  String? _refresh;
  int clearCalls = 0;

  @override
  Future<void> saveAccount(AuthAccount account) async {
    _account = account;
    _access = account.accessToken;
    _refresh = account.refreshToken;
  }

  @override
  Future<AuthAccount?> readAccount() async => _account?.copyWith(
        accessToken: _access,
        refreshToken: _refresh,
      );

  @override
  Future<String?> readAccessToken() async => _access;

  @override
  Future<String?> readRefreshToken() async => _refresh;

  @override
  Future<void> updateTokens({
    required String accessToken,
    String? refreshToken,
  }) async {
    _access = accessToken;
    if (refreshToken != null) _refresh = refreshToken;
  }

  @override
  Future<void> clear() async {
    clearCalls++;
    _account = null;
    _access = null;
    _refresh = null;
  }
}

class _QaAuthRepository extends AuthRepository {
  _QaAuthRepository(this._storage)
      : super(
          apiClient: ApiClient(tokenStorage: _storage),
        );

  final _QaTokenStorage _storage;
  bool failLogin = false;
  int logoutCalls = 0;

  @override
  Future<AuthAccount> login({
    required String email,
    required String password,
  }) async {
    if (failLogin) {
      throw const ApiException('Invalid email or password.', statusCode: 401);
    }
    final acct = AuthAccount(
      userId: 'user-qa-1',
      name: 'QA Learner',
      email: email.trim(),
      username: 'qalearner',
      accessToken: 'tok-qa',
      refreshToken: 'ref-qa',
      isGuest: false,
    );
    await _storage.saveAccount(acct);
    return acct;
  }

  @override
  Future<void> logout() async {
    logoutCalls++;
  }
}

class _QaAppStateRepository extends AppStateRepository {
  _QaAppStateRepository(SecureTokenStorage storage)
      : super(apiClient: ApiClient(tokenStorage: storage));

  FocusPathAppState? remoteState;
  final List<Map<String, dynamic>> savedPayloads = [];

  @override
  Future<FocusPathAppState?> fetchRemoteState() async => remoteState;

  @override
  Future<void> saveRemoteState(FocusPathAppState state) async {
    remoteState = state;
    savedPayloads.add(state.toJson());
  }
}

class _QaAiRepository extends AiRepository {
  _QaAiRepository(SecureTokenStorage storage)
      : super(apiClient: ApiClient(tokenStorage: storage));

  bool failRoadmap = false;
  bool failMilestoneActions = false;

  @override
  Future<GoalRoadmapData> generateRoadmap({
    required String title,
    String why = '',
  }) async {
    if (failRoadmap) {
      throw const ApiException('AI service offline', statusCode: 503);
    }
    return GoalRoadmapData(
      quote: 'Consistency wins for $title.',
      shortMilestones: [
        RoadmapMilestoneItem(
          title: 'Starter block',
          description: 'Finish 3 structured drills on $title.',
        ),
      ],
      midMilestone: RoadmapMilestoneItem(
        title: 'Build independently',
        description: 'Deliver a standalone milestone project for $title.',
      ),
      longMilestone: RoadmapMilestoneItem(
        title: 'Mastery',
        description: 'Confidently ship real outcomes in $title.',
      ),
      tasks: ['Complete starter drill for $title'],
    );
  }

  @override
  Future<MilestoneSuggestionSet> generateMilestoneActions({
    required String goalTitle,
    String goalWhy = '',
    required String milestoneType,
    required String milestoneTitle,
    required String milestoneDescription,
    required double progress,
  }) async {
    if (failMilestoneActions) {
      throw const ApiException(
        'Rate limited',
        statusCode: 429,
        details: 'Please retry in a moment.',
      );
    }
    return const MilestoneSuggestionSet(
      tasks: [
        MilestoneActionSuggestion(
          title: 'AI Suggested Task Alpha',
          description: 'Complete concrete action step.',
          priority: 'high',
          duration: 25,
        ),
      ],
      practices: [
        MilestoneActionSuggestion(
          title: 'AI Suggested Practice Beta',
          description: 'Run a focused 25-minute drill.',
          priority: 'medium',
          duration: 25,
        ),
      ],
    );
  }
}

class _QaPartnerRepository extends PartnerRepository {
  _QaPartnerRepository(SecureTokenStorage storage)
      : super(apiClient: ApiClient(tokenStorage: storage));

  bool failSearch = false;
  bool failInvite = false;
  PartnerOverviewData overviewData = const PartnerOverviewData();
  final List<String> invitedReceivers = [];
  final List<String> respondedIds = [];
  final List<String> interactionsSent = [];

  @override
  Future<PartnerOverviewData> fetchOverview() async => overviewData;

  @override
  Future<List<PartnerProfile>> searchUsers(String query) async {
    if (failSearch) {
      throw const ApiException('Search service unavailable.', statusCode: 503);
    }
    if (query.toLowerCase().contains('nobody')) return const [];
    return const [
      PartnerProfile(
        userId: 'friend-1',
        displayName: 'Sam Rivera',
        username: 'samstudy',
        avatar: '🦉',
      ),
    ];
  }

  @override
  Future<PartnerInvitation> sendInvite({
    required String receiverId,
    required String goalId,
    required String goalTitle,
  }) async {
    if (failInvite) {
      throw const ApiException('Already invited this user.', statusCode: 400);
    }
    invitedReceivers.add(receiverId);
    return PartnerInvitation(
      id: 'inv-1',
      goalId: goalId,
      goalTitle: goalTitle,
      goalDescription: '',
      senderId: 'user-qa-1',
      receiverId: receiverId,
      status: 'pending',
      partner: const PartnerProfile(
        userId: 'friend-1',
        displayName: 'Sam Rivera',
        username: 'samstudy',
      ),
    );
  }

  @override
  Future<PartnerInvitation> respondToInvite({
    required String invitationId,
    required String status,
  }) async {
    respondedIds.add('$invitationId:$status');
    return const PartnerInvitation(
      id: 'part-1',
      goalId: 'g-shared',
      goalTitle: 'Shared Flutter Mastery',
      goalDescription: 'Build together',
      senderId: 'friend-1',
      receiverId: 'user-qa-1',
      status: 'accepted',
      partner: PartnerProfile(
        userId: 'friend-1',
        displayName: 'Sam Rivera',
        username: 'samstudy',
      ),
    );
  }

  @override
  Future<void> sendInteraction({
    required String partnershipId,
    required String type,
    String? message,
  }) async {
    interactionsSent.add('$partnershipId:$type');
  }
}

class _QaLockService extends FocusShieldLockService {
  bool pinned = false;
  int startCalls = 0;
  int stopCalls = 0;

  @override
  bool get isAndroid => true;

  @override
  Future<void> enableWakelock() async {}

  @override
  Future<void> disableWakelock() async {}

  @override
  Future<bool> startStrictScreenLock() async {
    startCalls++;
    pinned = true;
    return true;
  }

  @override
  Future<bool> stopStrictScreenLock() async {
    stopCalls++;
    pinned = false;
    return true;
  }

  @override
  Future<bool> isInStrictScreenLock() async => pinned;
}

class _QaNotificationService extends NotificationService {
  NotificationScheduleResult nextReminderResult =
      const NotificationScheduleResult(scheduled: true, usedExactAlarm: true);
  int focusScheduleCalls = 0;
  int focusCancelCalls = 0;
  int focusChimeCalls = 0;
  int reminderScheduleCalls = 0;
  int reminderCancelCalls = 0;
  int partnerNotifCalls = 0;
  int dailyStreakScheduleCalls = 0;
  int dailyStreakCancelCalls = 0;
  bool? lastStreakCompletedToday;
  String? lastStreakPartnerName;
  int? lastStreakCount;
  bool? lastStreakEnabled;

  @override
  Future<void> initialize() async {}

  @override
  Future<NotificationScheduleResult> scheduleFocusTimerCompletion({
    required Duration remaining,
    required String taskTitle,
    bool requestPermission = false,
  }) async {
    focusScheduleCalls++;
    return const NotificationScheduleResult(
      scheduled: true,
      usedExactAlarm: true,
    );
  }

  bool? lastCompletionChimePlaySound;
  int testAlarmCalls = 0;
  int? lastTestAlarmSeconds;

  @override
  Future<void> showFocusCompletionChime({
    required String taskTitle,
    bool playSound = true,
  }) async {
    focusChimeCalls++;
    lastCompletionChimePlaySound = playSound;
  }

  @override
  Future<NotificationScheduleResult> scheduleTestAlarmInSeconds({
    int seconds = 5,
    bool requestPermission = true,
  }) async {
    testAlarmCalls++;
    lastTestAlarmSeconds = seconds;
    return const NotificationScheduleResult(
      scheduled: true,
      usedExactAlarm: true,
    );
  }

  @override
  Future<void> cancelFocusTimerNotification() async {
    focusCancelCalls++;
  }

  @override
  Future<NotificationScheduleResult> scheduleItemReminder({
    required int id,
    required DateTime scheduledAt,
    required String title,
    String? body,
    String? payload,
    bool requestPermission = true,
  }) async {
    reminderScheduleCalls++;
    return nextReminderResult;
  }

  @override
  Future<void> cancelNotification(int id) async {
    reminderCancelCalls++;
  }

  @override
  Future<void> showPartnerNotification({
    required int offsetId,
    required String title,
    required String body,
    String? payload,
  }) async {
    partnerNotifCalls++;
  }

  @override
  Future<NotificationScheduleResult> scheduleSmartDailyStreakReminder({
    required bool enabled,
    required int hour,
    required int minute,
    required bool completedToday,
    required int streak,
    String? activePartnerName,
    DateTime? nowOverride,
    bool requestPermission = false,
  }) async {
    lastStreakEnabled = enabled;
    lastStreakCompletedToday = completedToday;
    lastStreakPartnerName = activePartnerName;
    lastStreakCount = streak;
    if (!enabled) {
      dailyStreakCancelCalls++;
      return const NotificationScheduleResult(scheduled: false);
    }
    dailyStreakScheduleCalls++;
    return const NotificationScheduleResult(
      scheduled: true,
      usedExactAlarm: true,
    );
  }

  @override
  Future<void> cancelDailyStreakReminder() async {
    dailyStreakCancelCalls++;
  }
}

class _QaSoundEffectsService extends SoundEffectsService {
  int taskDoneCalls = 0;
  int focusCompleteCalls = 0;

  @override
  Future<void> playTaskDone({bool enabled = true}) async {
    if (enabled) taskDoneCalls++;
  }

  @override
  Future<void> playFocusComplete({bool enabled = true}) async {
    if (enabled) focusCompleteCalls++;
  }

  @override
  Future<void> dispose() async {}
}

class _QaAmbientAudioService extends AmbientAudioService {
  final List<String> playedScenes = [];
  double currentVol = 0.65;
  int pauseCalls = 0;
  int resumeCalls = 0;
  int stopCalls = 0;
  String _scene = AmbientSoundCatalog.silenceId;

  @override
  String get currentSceneId => _scene;

  @override
  double get volume => currentVol;

  @override
  Future<void> playScene(String sceneId, {double? volume}) async {
    _scene = AmbientSoundCatalog.normalizeId(sceneId);
    if (volume != null) currentVol = volume.clamp(0.0, 1.0);
    if (_scene == AmbientSoundCatalog.silenceId) {
      stopCalls++;
    } else {
      playedScenes.add(_scene);
    }
  }

  @override
  Future<void> setVolume(double volume) async {
    currentVol = volume.clamp(0.0, 1.0);
  }

  @override
  Future<void> pause({bool fade = true}) async => pauseCalls++;

  @override
  Future<void> resume({bool fade = true}) async => resumeCalls++;

  @override
  Future<void> stop({bool fade = true}) async => stopCalls++;

  @override
  Future<void> dispose() async {}
}

void _setPhoneViewport(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  final listScrollable = find
      .descendant(
        of: find.byType(ListView).first,
        matching: find.byType(Scrollable),
      )
      .first;
  await tester.scrollUntilVisible(
    finder,
    180,
    scrollable: listScrollable,
  );
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('com.focuspath/device_info'),
      (call) async => call.method == 'getLocalTimezone' ? 'Asia/Dhaka' : null,
    );
  });

  // =========================================================================
  // 1. Auth, Guest Mode, Sign-Out Cleanup & Zero Mentor Mode
  // =========================================================================
  testWidgets(
    'QA 1: Auth validation, Guest Mode, sign-out cleanup, and zero Mentor Mode at 360x800',
    (tester) async {
      _setPhoneViewport(tester, const Size(360, 800));
      final storage = _QaTokenStorage();
      final authRepo = _QaAuthRepository(storage)..failLogin = true;
      final stateRepo = _QaAppStateRepository(storage);
      final partnerRepo = _QaPartnerRepository(storage)
        ..overviewData = const PartnerOverviewData(
          incoming: [
            PartnerInvitation(
              id: 'inv-leak',
              goalId: 'g1',
              goalTitle: 'Leaky Goal',
              goalDescription: '',
              senderId: 'u2',
              receiverId: 'user-qa-1',
              status: 'pending',
              partner: PartnerProfile(
                userId: 'u2',
                displayName: 'Alex',
                username: 'alex',
              ),
            ),
          ],
        );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            secureTokenStorageProvider.overrideWithValue(storage),
            authRepositoryProvider.overrideWithValue(authRepo),
            appStateRepositoryProvider.overrideWithValue(stateRepo),
            partnerRepositoryProvider.overrideWithValue(partnerRepo),
            aiRepositoryProvider.overrideWithValue(_QaAiRepository(storage)),
            notificationServiceProvider.overrideWithValue(_QaNotificationService()),
            focusShieldLockServiceProvider.overrideWithValue(_QaLockService()),
            ambientAudioServiceProvider.overrideWithValue(_QaAmbientAudioService()),
          ],
          child: const FocusPathApp(useGoogleFonts: false, showSplash: false),
        ),
      );
      await tester.pumpAndSettle();

      // Verify minimalist AuthScreen: logo, short tagline, 2 fields only, Log In CTA, simple toggle
      expect(find.text('Focus deeply. Grow steadily.'), findsOneWidget);
      expect(find.byType(TextFormField), findsNWidgets(2));
      expect(find.text('Continue as guest'), findsNothing);
      expect(find.textContaining('YOUR PERSONAL FOCUS JOURNEY'), findsNothing);

      // Empty login submit triggers validation
      await tester.tap(find.widgetWithText(ElevatedButton, 'Log In'));
      await tester.pump();
      expect(find.text('Enter a valid email address.'), findsOneWidget);
      expect(find.text('Password must be at least 6 characters.'), findsOneWidget);

      // Invalid credentials show clean API error
      await tester.enterText(find.byType(TextFormField).at(0), 'qa@focuspath.app');
      await tester.enterText(find.byType(TextFormField).at(1), 'wrongpass');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Log In'));
      await tester.pumpAndSettle();
      expect(find.text('Invalid email or password.'), findsOneWidget);

      // Switch to Sign Up via simple bottom toggle -> stays clean with Email + Password only
      await tester.ensureVisible(find.widgetWithText(TextButton, 'Sign Up'));
      await tester.tap(find.widgetWithText(TextButton, 'Sign Up'));
      await tester.pumpAndSettle();
      expect(find.byType(TextFormField), findsNWidgets(2));
      expect(find.widgetWithText(ElevatedButton, 'Sign Up'), findsOneWidget);
      await tester.tap(find.widgetWithText(ElevatedButton, 'Sign Up'));
      await tester.pump();
      expect(find.text('Password must be at least 6 characters.'), findsOneWidget);

      // Switch back to Log In, sign in cleanly, load partners, then sign out
      await tester.ensureVisible(find.widgetWithText(TextButton, 'Log In'));
      await tester.tap(find.widgetWithText(TextButton, 'Log In'));
      await tester.pumpAndSettle();
      authRepo.failLogin = false;
      await tester.enterText(find.byType(TextFormField).at(0), 'qa@focuspath.app');
      await tester.enterText(find.byType(TextFormField).at(1), 'goodpass123');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Log In'));
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(FocusPathApp)),
      );
      expect(container.read(authControllerProvider).status, AuthStatus.authenticated);
      expect(container.read(partnerControllerProvider).overview.incoming.length, 1);

      // Sign out must clear tokens, auth state, AND partner state
      await container.read(authControllerProvider.notifier).signOut();
      await tester.pumpAndSettle();
      expect(storage.clearCalls, greaterThanOrEqualTo(1));
      expect(container.read(authControllerProvider).status, AuthStatus.unauthenticated);
      expect(container.read(partnerControllerProvider).overview.incoming, isEmpty);

      // Enter Guest Mode & verify zero Mentor Mode anywhere
      await container.read(authControllerProvider.notifier).continueAsGuest();
      await tester.pumpAndSettle();

      expect(find.textContaining('Mentor'), findsNothing);
      expect(find.textContaining('mentor'), findsNothing);
    },
  );

  // =========================================================================
  // 2. Full Navigation & Responsive Layout at 360x800 and 412x915
  // =========================================================================
  for (final viewport in const [Size(360, 800), Size(412, 915)]) {
    testWidgets(
      'QA 2: Full navigation & responsive layout overflow audit at ${viewport.width.toInt()}x${viewport.height.toInt()}',
      (tester) async {
        _setPhoneViewport(tester, viewport);
        final storage = _QaTokenStorage();
        final notif = _QaNotificationService();
        final lock = _QaLockService();
        final audio = _QaAmbientAudioService();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              secureTokenStorageProvider.overrideWithValue(storage),
              aiRepositoryProvider.overrideWithValue(_QaAiRepository(storage)),
              partnerRepositoryProvider.overrideWithValue(_QaPartnerRepository(storage)),
              notificationServiceProvider.overrideWithValue(notif),
              focusShieldLockServiceProvider.overrideWithValue(lock),
              ambientAudioServiceProvider.overrideWithValue(audio),
            ],
            child: const FocusPathApp(useGoogleFonts: false, showSplash: false),
          ),
        );
        await tester.pumpAndSettle();

        final container = ProviderScope.containerOf(
          tester.element(find.byType(FocusPathApp)),
        );
        await container.read(authControllerProvider.notifier).continueAsGuest();
        await tester.pumpAndSettle();

        // Visit all 5 bottom tabs
        for (final label in ['Goals', 'To-Do', 'Practice', 'Profile', 'Home']) {
          await tester.tap(
            find.descendant(
              of: find.byType(NavigationBar),
              matching: find.text(label),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.textContaining('Mentor'), findsNothing);
        }

        // Open Navigation Drawer and visit Roadmap (+ Stage Lesson), Daily Plan, Weekly Review
        Future<void> openDrawerAndTap(String item) async {
          await tester.tap(find.byTooltip('Open navigation menu'));
          await tester.pumpAndSettle();
          expect(find.textContaining('Mentor'), findsNothing);
          await tester.tap(
            find.descendant(of: find.byType(Drawer), matching: find.text(item)),
          );
          await tester.pumpAndSettle();
        }

        await openDrawerAndTap('Roadmap');
        expect(find.byType(RoadmapScreen), findsOneWidget);
        // Open Stage 1 lesson
        await tester.tap(find.textContaining('Find your true direction').first);
        await tester.pumpAndSettle();
        await tester.pageBack();
        await tester.pumpAndSettle();
        await tester.pageBack();
        await tester.pumpAndSettle();

        await openDrawerAndTap('Daily Plan & Focus Shield');
        expect(find.byType(DailyPlanScreen), findsOneWidget);
        await tester.pageBack();
        await tester.pumpAndSettle();

        await openDrawerAndTap('Weekly Review');
        expect(find.byType(WeeklyReviewScreen), findsOneWidget);
        await tester.pageBack();
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
      },
    );
  }

  // =========================================================================
  // 3. Goals CRUD, AI Roadmap Success + Offline Fallback & Milestone Locking
  // =========================================================================
  testWidgets(
    'QA 3: Goals create/edit/delete, AI failure fallback + retry, and sequential milestone locking',
    (tester) async {
      _setPhoneViewport(tester, const Size(360, 800));
      final storage = _QaTokenStorage();
      final aiRepo = _QaAiRepository(storage)..failRoadmap = true;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            secureTokenStorageProvider.overrideWithValue(storage),
            aiRepositoryProvider.overrideWithValue(aiRepo),
            partnerRepositoryProvider.overrideWithValue(_QaPartnerRepository(storage)),
            notificationServiceProvider.overrideWithValue(_QaNotificationService()),
            focusShieldLockServiceProvider.overrideWithValue(_QaLockService()),
            ambientAudioServiceProvider.overrideWithValue(_QaAmbientAudioService()),
          ],
          child: MaterialApp(
            home: Scaffold(body: GoalsScreen(onNavigateToTab: (_) {})),
          ),
        ),
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(GoalsScreen)),
      );
      await container.read(authControllerProvider.notifier).continueAsGuest();
      await tester.pumpAndSettle();

      // Empty title rejected gracefully
      await tester.tap(find.text('Create goal'));
      await tester.pump();
      expect(find.text('Give your goal a name first.'), findsOneWidget);

      // Create goal while AI is offline -> graceful fallback & Retry AI button
      await tester.enterText(
        find.byType(TextField).at(0),
        'Build Offline-First Android Apps With Flutter And Clean Architecture',
      );
      await tester.enterText(
        find.byType(TextField).at(1),
        'Ship reliable tools that work anywhere.',
      );
      await tester.tap(find.text('Create goal'));
      await tester.pumpAndSettle();

      var goal = container.read(authControllerProvider).appState.goals.first;
      expect(goal.roadmapGenerationFailed, isTrue);
      expect(goal.isMidUnlocked, isFalse);
      expect(goal.isLongUnlocked, isFalse);
      expect(find.text('Retry AI'), findsOneWidget);

      // Retry AI once backend recovers -> roadmap populates cleanly
      aiRepo.failRoadmap = false;
      await _scrollTo(tester, find.text('Retry AI'));
      await tester.tap(find.text('Retry AI'));
      await tester.pumpAndSettle();

      goal = container.read(authControllerProvider).appState.goals.first;
      expect(goal.roadmapGenerationFailed, isFalse);
      expect(goal.roadmap?.hasGeneratedContent, isTrue);

      // Edit goal title & why via controller / UI
      await container.read(authControllerProvider.notifier).updateGoal(
            goal.id,
            title: 'Master Flutter Architecture',
            why: 'Build fast, rock-solid mobile apps.',
            nextStep: 'Write widget tests',
          );
      await tester.pumpAndSettle();
      goal = container.read(authControllerProvider).appState.goals.first;
      expect(goal.title, 'Master Flutter Architecture');
      expect(goal.why, 'Build fast, rock-solid mobile apps.');

      // Open MilestoneActionSheet when AI fails -> clean error state & Retry button
      aiRepo.failMilestoneActions = true;
      showModalBottomSheet<void>(
        context: tester.element(find.byType(GoalsScreen)),
        isScrollControlled: true,
        builder: (_) => MilestoneActionSheet(
          goal: goal,
          tier: 'short',
          onNavigateToTab: (_) {},
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Rate limited'), findsOneWidget);

      // Retry MilestoneActionSheet -> succeeds and adds AI task
      aiRepo.failMilestoneActions = false;
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('AI Suggested Task Alpha'), findsOneWidget);
      await tester.tap(find.text('Add task').first);
      await tester.pumpAndSettle();
      expect(
        container
            .read(authControllerProvider)
            .appState
            .todos
            .any((t) => t['title'] == 'AI Suggested Task Alpha'),
        isTrue,
      );
      Navigator.of(tester.element(find.byType(MilestoneActionSheet))).pop();
      await tester.pumpAndSettle();

      // Delete goal cleanly
      final goalCountBefore =
          container.read(authControllerProvider).appState.goals.length;
      await container.read(authControllerProvider.notifier).deleteGoal(goal.id);
      await tester.pumpAndSettle();
      expect(
        container.read(authControllerProvider).appState.goals.length,
        goalCountBefore - 1,
      );
    },
  );

  // =========================================================================
  // 4. Personal To-Dos, Practice, Daily Plan & Working Checkboxes Everywhere
  // =========================================================================
  testWidgets(
    'QA 4: Personal To-Do CRUD, double-tap protection, reminders, and working checkboxes recalculate XP & sync payload',
    (tester) async {
      _setPhoneViewport(tester, const Size(360, 800));
      final storage = _QaTokenStorage();
      final notif = _QaNotificationService();
      final stateRepo = _QaAppStateRepository(storage);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            secureTokenStorageProvider.overrideWithValue(storage),
            appStateRepositoryProvider.overrideWithValue(stateRepo),
            aiRepositoryProvider.overrideWithValue(_QaAiRepository(storage)),
            notificationServiceProvider.overrideWithValue(notif),
            ambientAudioServiceProvider.overrideWithValue(_QaAmbientAudioService()),
          ],
          child: const MaterialApp(home: Scaffold(body: TodosScreen())),
        ),
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(TodosScreen)),
      );
      await container.read(authControllerProvider.notifier).continueAsGuest();
      await tester.pumpAndSettle();

      final initialXp = container.read(authControllerProvider).appState.xp;

      // Rapid double-tap on Save task creates only ONE task
      await tester.enterText(find.byType(TextField).first, 'Double-tap test task');
      await _scrollTo(tester, find.text('Save task'));
      await tester.tap(find.text('Save task'));
      await tester.tap(find.text('Save task'));
      await tester.pumpAndSettle();

      final matching = container
          .read(authControllerProvider)
          .appState
          .todos
          .where((t) => t['title'] == 'Double-tap test task')
          .toList();
      expect(matching.length, 1);

      // Toggle checkbox -> immediately recalculates XP (+15 XP) & streak
      final taskId = matching.first['id'].toString();
      final feedback = await container
          .read(authControllerProvider.notifier)
          .toggleTodo(taskId, true);
      await tester.pumpAndSettle();
      expect(feedback?.xpEarned, greaterThanOrEqualTo(15));
      expect(
        container.read(authControllerProvider).appState.xp,
        greaterThanOrEqualTo(initialXp + 15),
      );

      // Schedule reminder (exact -> inexact -> permission denied)
      notif.nextReminderResult = const NotificationScheduleResult(
        scheduled: true,
        usedExactAlarm: false,
      );
      final resInexact = await container
          .read(authControllerProvider.notifier)
          .scheduleTodoReminder(taskId);
      expect(resInexact.scheduled, isTrue);
      expect(resInexact.usedExactAlarm, isFalse);

      // Delete task cancels notification
      await container.read(authControllerProvider.notifier).deleteTodo(taskId);
      expect(notif.reminderCancelCalls, greaterThanOrEqualTo(1));

      // Verify Supabase payload shape matches web schema
      final payload = container.read(authControllerProvider).appState.toJson();
      expect(payload.containsKey('xp'), isTrue);
      expect(payload.containsKey('streak'), isTrue);
      expect(payload.containsKey('todos'), isTrue);
      expect(payload.containsKey('practices'), isTrue);
      expect(payload.containsKey('daily'), isTrue);
      expect(payload.containsKey('habits'), isTrue);
      expect(payload.containsKey('shield'), isTrue);
    },
  );

  // =========================================================================
  // 5. Focus Shield Natural 00:00 Completion, Break Preservation, Early Abandon
  // =========================================================================
  testWidgets(
    'QA 5: Focus Shield has NO Complete Now, auto-completes at 00:00 with chime/XP/unpin, preserves break time, and abandons cleanly',
    (tester) async {
      _setPhoneViewport(tester, const Size(360, 800));
      final storage = _QaTokenStorage();
      final lock = _QaLockService();
      final notif = _QaNotificationService();
      final audio = _QaAmbientAudioService();
      final sfx = _QaSoundEffectsService();

      var fakeNow = DateTime(2026, 12, 24, 10, 0, 0);
      CompletionFeedback? completedResult;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            secureTokenStorageProvider.overrideWithValue(storage),
            focusShieldLockServiceProvider.overrideWithValue(lock),
            notificationServiceProvider.overrideWithValue(notif),
            ambientAudioServiceProvider.overrideWithValue(audio),
            soundEffectsServiceProvider.overrideWithValue(sfx),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ElevatedButton(
                        onPressed: () async {
                          completedResult = await Navigator.of(context)
                              .push<CompletionFeedback?>(
                            MaterialPageRoute<CompletionFeedback?>(
                              builder: (_) => FocusShieldScreen(
                                taskTitle: 'Natural Completion Task',
                                durationMinutes: 25,
                                strictLockEnabled: true,
                                linkedItemId: 'qa-task-1',
                                linkedItemType: 'task',
                                nowProvider: () => fakeNow,
                              ),
                            ),
                          );
                        },
                        child: const Text('Start Natural'),
                      ),
                      ElevatedButton(
                        onPressed: () async {
                          completedResult = await Navigator.of(context)
                              .push<CompletionFeedback?>(
                            MaterialPageRoute<CompletionFeedback?>(
                              builder: (_) => FocusShieldScreen(
                                taskTitle: 'Abandon Test Task',
                                durationMinutes: 25,
                                strictLockEnabled: false,
                                linkedItemId: 'qa-task-2',
                                linkedItemType: 'task',
                                nowProvider: () => fakeNow,
                              ),
                            ),
                          );
                        },
                        child: const Text('Start Abandon'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      final container = ProviderScope.containerOf(
        tester.element(find.text('Start Natural')),
      );
      await container.read(authControllerProvider.notifier).continueAsGuest();
      await container.read(authControllerProvider.notifier).updateDailySettings(
            sound: 'rain',
          );
      // Add two linked tasks
      final base = container.read(authControllerProvider).appState;
      await container.read(authControllerProvider.notifier).createTodo(
            title: 'Placeholder',
          );
      // Inject deterministic IDs for linked-task assertions
      final todosWithIds = [
        {
          'id': 'qa-task-1',
          'title': 'Natural Completion Task',
          'done': false,
          'priority': 'high',
          'duration': 25,
        },
        {
          'id': 'qa-task-2',
          'title': 'Abandon Test Task',
          'done': false,
          'priority': 'medium',
          'duration': 25,
        },
        ...base.todos,
      ];
      await container.read(authControllerProvider.notifier).createPractice(
            title: 'QA Drill',
          );
      // Set exact todos directly via helper state update (re-create with known state)
      container.read(authControllerProvider.notifier).state = container
          .read(authControllerProvider)
          .copyWith(appState: base.copyWith(todos: todosWithIds, sound: 'rain'));
      await tester.pumpAndSettle();

      // --- Part A: Natural completion at 00:00 ---
      final xpBeforeNatural = container.read(authControllerProvider).appState.xp;
      final sessionsBefore =
          container.read(authControllerProvider).appState.focusSessions;

      await tester.tap(find.text('Start Natural'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Verify NO "Complete now" button exists
      expect(find.text('Complete now'), findsNothing);
      expect(find.text('25:00'), findsOneWidget);
      expect(audio.playedScenes, contains('rain'));
      expect(lock.startCalls, 1);

      // Advance 5 minutes, take a 5-min break, finish break -> must preserve 20:00 remaining!
      fakeNow = fakeNow.add(const Duration(minutes: 5));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('20:00'), findsOneWidget);

      await tester.ensureVisible(find.text('Take a 5m break'));
      await tester.tap(find.text('Take a 5m break'));
      await tester.pump();
      expect(find.text('SHORT BREAK'), findsOneWidget);

      fakeNow = fakeNow.add(const Duration(minutes: 5));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(find.text('20:00'), findsOneWidget);

      // Resume focus block and fast-forward remaining 20 minutes to 00:00
      await tester.ensureVisible(find.text('Resume session'));
      await tester.tap(find.text('Resume session'));
      await tester.pump();

      fakeNow = fakeNow.add(const Duration(minutes: 20));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      // Must auto-complete cleanly!
      expect(find.text('Start Natural'), findsOneWidget);
      expect(completedResult, isNotNull);
      expect(completedResult!.xpEarned, greaterThan(0));
      expect(sfx.focusCompleteCalls, 1);
      expect(notif.focusChimeCalls, 1);
      expect(notif.lastCompletionChimePlaySound, isFalse);
      expect(audio.stopCalls, greaterThanOrEqualTo(1));
      expect(lock.stopCalls, greaterThanOrEqualTo(1));

      final afterNatural = container.read(authControllerProvider).appState;
      expect(afterNatural.xp, greaterThan(xpBeforeNatural));
      expect(afterNatural.focusSessions, sessionsBefore + 1);
      expect(
        afterNatural.todos.firstWhere((t) => t['id'] == 'qa-task-1')['done'],
        isTrue,
      );

      // --- Part B: Early Exit / Abandon Session (before 00:00) ---
      completedResult = null;
      final xpBeforeAbandon = afterNatural.xp;
      final sessionsBeforeAbandon = afterNatural.focusSessions;
      final chimesBeforeAbandon = notif.focusChimeCalls;

      await tester.tap(find.text('Start Abandon'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      fakeNow = fakeNow.add(const Duration(minutes: 3));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('22:00'), findsOneWidget);

      // Tapping End early opens confirmation dialog -> Keep focusing keeps timer alive
      await tester.ensureVisible(find.text('End early / Abandon session'));
      await tester.tap(find.text('End early / Abandon session'));
      await tester.pumpAndSettle();
      expect(find.text('Abandon focus session?'), findsOneWidget);

      await tester.tap(find.text('Keep focusing'));
      await tester.pumpAndSettle();
      expect(find.text('22:00'), findsOneWidget);

      // Confirm Abandon session -> logs early exit, zero XP, task stays incomplete, no chime
      await tester.tap(find.text('End early / Abandon session'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Abandon session'));
      await tester.pumpAndSettle();

      expect(find.text('Start Abandon'), findsOneWidget);
      expect(completedResult, isNull);
      expect(notif.focusChimeCalls, chimesBeforeAbandon);

      final afterAbandon = container.read(authControllerProvider).appState;
      expect(afterAbandon.xp, xpBeforeAbandon);
      expect(afterAbandon.focusSessions, sessionsBeforeAbandon);
      expect(
        afterAbandon.todos.firstWhere((t) => t['id'] == 'qa-task-2')['done'],
        isFalse,
      );
      expect(afterAbandon.history.first['type'], 'focus_abandoned');
      expect(afterAbandon.history.first['completed'], isFalse);
      expect(afterAbandon.history.first['xp'], 0);
    },
  );

  // =========================================================================
  // 6. Daily Plan Ambient Preview, Volume 0-100%, & Disposal on Exit
  // =========================================================================
  testWidgets(
    'QA 6: DailyPlanScreen exposes all 5 sounds + Off, preview toggle, volume slider, and stops audio on exit',
    (tester) async {
      _setPhoneViewport(tester, const Size(360, 800));
      final storage = _QaTokenStorage();
      final audio = _QaAmbientAudioService();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            secureTokenStorageProvider.overrideWithValue(storage),
            ambientAudioServiceProvider.overrideWithValue(audio),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: ElevatedButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const DailyPlanScreen(),
                    ),
                  ),
                  child: const Text('Open Daily'),
                ),
              ),
            ),
          ),
        ),
      );
      final container = ProviderScope.containerOf(
        tester.element(find.text('Open Daily')),
      );
      await container.read(authControllerProvider.notifier).continueAsGuest();
      await tester.tap(find.text('Open Daily'));
      await tester.pumpAndSettle();

      // Scroll down to Focus ambience controls
      for (final label in [
        'Rain',
        'Real Classroom',
        'Library',
        'Forest',
        'Morning',
      ]) {
        final finder = find.text(label);
        await _scrollTo(tester, finder);
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }
      expect(container.read(authControllerProvider).appState.sound, 'morning');

      // Toggle Preview on -> plays morning
      await _scrollTo(tester, find.text('Preview'));
      await tester.tap(find.text('Preview'));
      await tester.pumpAndSettle();
      expect(audio.playedScenes, contains('morning'));
      expect(find.text('Stop preview'), findsOneWidget);

      // Drag volume slider
      final slider = find.byType(Slider);
      expect(slider, findsOneWidget);
      await tester.drag(slider, const Offset(-100, 0));
      await tester.pump();
      expect(audio.currentVol, lessThan(0.65));

      // Exiting DailyPlanScreen stops active preview cleanly
      final stopsBeforeExit = audio.stopCalls;
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(audio.stopCalls, greaterThan(stopsBeforeExit));
    },
  );

  // =========================================================================
  // 7. Profile, All Avatars, 0-XP Chart Edge Case & Study Partner Flow
  // =========================================================================
  testWidgets(
    'QA 7: Profile 0-XP edge values, all avatars normalization, and PartnerInviteSheet search/error/invite',
    (tester) async {
      _setPhoneViewport(tester, const Size(360, 800));
      final storage = _QaTokenStorage();
      final authRepo = _QaAuthRepository(storage);
      final partnerRepo = _QaPartnerRepository(storage);

      // Verify ActivityBarChart never crashes even with 0 values and very narrow width
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 24,
              child: ActivityBarChart(
                labels: ['Mon', 'Tue', 'Wed'],
                values: [0, 0, 0],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);

      // Verify all 14 web avatars + Focus Badges normalize cleanly
      for (final choice in FocusPathAvatar.choices) {
        final stored = FocusPathAvatar.normalizeForStorage(choice.value);
        expect(stored.trim().isNotEmpty, isTrue);
      }

      // Mount PartnerInviteSheet as signed-in user
      const sampleGoal = GoalSummary(
        id: 'g-coop',
        title: 'Ship FocusPath Android',
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            secureTokenStorageProvider.overrideWithValue(storage),
            authRepositoryProvider.overrideWithValue(authRepo),
            appStateRepositoryProvider.overrideWithValue(_QaAppStateRepository(storage)),
            partnerRepositoryProvider.overrideWithValue(partnerRepo),
            notificationServiceProvider.overrideWithValue(_QaNotificationService()),
          ],
          child: const MaterialApp(
            home: Scaffold(body: PartnerInviteSheet(goal: sampleGoal)),
          ),
        ),
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(PartnerInviteSheet)),
      );
      await container.read(authControllerProvider.notifier).signIn(
            email: 'qa@focuspath.app',
            password: 'password123',
          );
      await tester.pumpAndSettle();

      // < 2 chars shows empty guidance
      await tester.enterText(find.byType(TextField), 's');
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('Find a study partner'), findsOneWidget);

      // Search with no results
      await tester.enterText(find.byType(TextField), 'nobodyhere');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.text('No matching users found'), findsOneWidget);

      // Search API error shows clean user message (no raw "ApiException(...)")
      partnerRepo.failSearch = true;
      await tester.enterText(find.byType(TextField), 'sam');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.text('Search service unavailable.'), findsOneWidget);
      expect(find.textContaining('ApiException'), findsNothing);

      // Search succeeds -> Invite fails cleanly -> Invite succeeds
      partnerRepo.failSearch = false;
      partnerRepo.failInvite = true;
      await tester.enterText(find.byType(TextField), 'samstudy');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.text('Sam Rivera'), findsOneWidget);

      await tester.tap(find.text('Invite'));
      await tester.pumpAndSettle();
      expect(find.text('Already invited this user.'), findsOneWidget);

      partnerRepo.failInvite = false;
      await tester.tap(find.text('Invite'));
      await tester.pumpAndSettle();
      expect(partnerRepo.invitedReceivers, contains('friend-1'));
    },
  );

  // =========================================================================
  // 8. Corrupted / Malformed Backend JSON Resilience & Profile 0-XP Screen
  // =========================================================================
  testWidgets(
    'QA 8: Corrupted backend JSON with nulls, string numbers, negative values, and unknown status never crashes',
    (tester) async {
      _setPhoneViewport(tester, const Size(360, 800));
      final corrupted = <String, dynamic>{
        'profile': null,
        'xp': '250',
        'streak': -4,
        'focusSessions': '7',
        'pauseCount': null,
        'minutes': 'invalid',
        'sound': null,
        'completed': [0, '1', null, 'bad'],
        'activeDays': [null, '2026-12-24'],
        'daily': null,
        'habits': 'corrupted',
        'shield': null,
        'review': null,
        'goals': [
          null,
          {
            'id': 'g-weird',
            'title': 'Resilient Goal',
            'status': 'unexpected_backend_status',
            'shortProgress': '65.5',
            'midProgress': -10,
            'longProgress': 150,
            'goalXP': '90',
            'log': [null, {'date': '2026-12-24', 'text': 'Note', 'progress': '40'}],
          },
        ],
        'todos': 'not-a-list',
        'practices': [null, {'id': 'p1', 'title': 'Drill'}],
        'history': [null],
      };

      final parsed = FocusPathAppState.fromJson(corrupted);
      expect(parsed.xp, 250);
      expect(parsed.streak, 0);
      expect(parsed.focusSessions, 7);
      expect(parsed.minutesTarget, 25);
      expect(parsed.completedStages, [0, 1]);
      expect(parsed.activeDays, ['2026-12-24']);
      expect(parsed.goals.length, 1);
      expect(parsed.goals.first.shortProgress, 65.5);
      expect(parsed.goals.first.midProgress, 0.0);
      expect(parsed.goals.first.longProgress, 100.0);
      expect(parsed.goals.first.goalXp, 90);
      expect(parsed.todos, isEmpty);
      expect(parsed.practices.length, 1);
      expect(parsed.history, isEmpty);

      // Also verify PartnerOverviewData survives malformed payloads
      final partnerParsed = PartnerOverviewData.fromJson({
        'incoming': [
          null,
          {
            'id': 'p-1',
            'goal_title': 'Test',
            'shared_weekly_xp': '120',
            'partner_streak': -2,
          },
        ],
        'active': 'bad',
        'interactions': [null, {'id': 'i-1', 'xp_amount': '25'}],
      });
      expect(partnerParsed.incoming.length, 1);
      expect(partnerParsed.incoming.first.sharedWeeklyXp, 120);
      expect(partnerParsed.incoming.first.partnerStreak, 0);
      expect(partnerParsed.interactions.first.xpAmount, 25);

      // Render GoalsScreen + ProfileScreen with this corrupted-recovered state at 360x800
      final storage = _QaTokenStorage();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            secureTokenStorageProvider.overrideWithValue(storage),
            aiRepositoryProvider.overrideWithValue(_QaAiRepository(storage)),
            partnerRepositoryProvider.overrideWithValue(_QaPartnerRepository(storage)),
            notificationServiceProvider.overrideWithValue(_QaNotificationService()),
            ambientAudioServiceProvider.overrideWithValue(_QaAmbientAudioService()),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  Expanded(child: GoalsScreen(onNavigateToTab: (_) {})),
                ],
              ),
            ),
          ),
        ),
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(GoalsScreen)),
      );
      container.read(authControllerProvider.notifier).state = AuthSessionState(
        status: AuthStatus.guest,
        appState: parsed,
      );
      await tester.pumpAndSettle();

      // Expanding GoalCard details with unexpected backend status must NOT crash DropdownButtonFormField
      await _scrollTo(tester, find.textContaining('Target date, next step'));
      await tester.tap(find.textContaining('Target date, next step'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  // =========================================================================
  // 9. Regression: Completed Practice Session Edit -> Save Without Crash/XP Dupe
  // =========================================================================
  testWidgets(
    'QA 9: Editing and saving an already-completed Practice session preserves completion & XP with zero exceptions',
    (tester) async {
      _setPhoneViewport(tester, const Size(360, 800));
      final storage = _QaTokenStorage();
      final notif = _QaNotificationService();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            secureTokenStorageProvider.overrideWithValue(storage),
            notificationServiceProvider.overrideWithValue(notif),
            ambientAudioServiceProvider.overrideWithValue(_QaAmbientAudioService()),
          ],
          child: const MaterialApp(home: Scaffold(body: PracticeScreen())),
        ),
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(PracticeScreen)),
      );
      await container.read(authControllerProvider.notifier).continueAsGuest();
      await tester.pumpAndSettle();

      // 1. Create a practice session
      final created =
          await container.read(authControllerProvider.notifier).createPractice(
                title: 'Completed Drill Regression',
                duration: 25,
                plan: 'Original plan',
              );
      final practiceId = created['id'].toString();
      await tester.pumpAndSettle();

      // 2. Mark it completed -> earns +10 XP
      final feedback = await container
          .read(authControllerProvider.notifier)
          .togglePractice(practiceId, true);
      await tester.pumpAndSettle();
      expect(feedback?.xpEarned, greaterThanOrEqualTo(10));
      final xpAfterComplete = container.read(authControllerProvider).appState.xp;

      // 3. Scroll to the completed card, tap Edit, modify title & plan, tap Save changes
      await _scrollTo(tester, find.text('Completed Drill Regression'));
      final cardFinder = find.ancestor(
        of: find.text('Completed Drill Regression'),
        matching: find.byType(Container),
      ).first;
      final editBtn = find.descendant(
        of: cardFinder,
        matching: find.text('Edit'),
      );
      await _scrollTo(tester, editBtn);
      await tester.tap(editBtn);
      await tester.pumpAndSettle();

      expect(find.text('Edit practice session'), findsOneWidget);
      expect(
        find.text('Completed · Completion & XP preserved'),
        findsOneWidget,
      );

      // Edit title & plan inside the modal sheet
      final sheetFields = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(TextField),
      );
      await tester.enterText(sheetFields.at(0), 'Updated Completed Drill');
      await tester.enterText(sheetFields.at(1), 'Refined post-session notes');
      await tester.tap(find.text('Save changes'));
      // Pump through full bottom-sheet dismiss animation to verify zero controller-disposed errors
      await tester.pumpAndSettle(const Duration(milliseconds: 500));

      expect(tester.takeException(), isNull);

      final updated = container
          .read(authControllerProvider)
          .appState
          .practices
          .firstWhere((p) => p['id'] == practiceId);
      expect(updated['title'], 'Updated Completed Drill');
      expect(updated['plan'], 'Refined post-session notes');
      expect(updated['done'], isTrue);
      expect(updated['xpAwarded'], isTrue);
      expect(container.read(authControllerProvider).appState.xp, xpAfterComplete);
    },
  );

  // =========================================================================
  // 10. Theme Switcher (Day / Dark / Device) + Persistence + Dark Mode Rendering
  // =========================================================================
  testWidgets(
    'QA 10: ThemeMode switcher persists Day/Dark/Device and renders Dark Mode cleanly at 360x800',
    (tester) async {
      _setPhoneViewport(tester, const Size(360, 800));
      final storage = _QaTokenStorage();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            secureTokenStorageProvider.overrideWithValue(storage),
            aiRepositoryProvider.overrideWithValue(_QaAiRepository(storage)),
            partnerRepositoryProvider
                .overrideWithValue(_QaPartnerRepository(storage)),
            notificationServiceProvider
                .overrideWithValue(_QaNotificationService()),
            focusShieldLockServiceProvider.overrideWithValue(_QaLockService()),
            ambientAudioServiceProvider
                .overrideWithValue(_QaAmbientAudioService()),
          ],
          child: const FocusPathApp(useGoogleFonts: false, showSplash: false),
        ),
      );
      await tester.pumpAndSettle();

      final appContainer = ProviderScope.containerOf(
        tester.element(find.byType(FocusPathApp)),
      );
      await appContainer.read(authControllerProvider.notifier).continueAsGuest();
      await tester.pumpAndSettle();

      // Open Settings from Navigation Drawer
      await tester.tap(find.byTooltip('Open navigation menu'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(Drawer),
          matching: find.text('Settings'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SettingsScreen), findsOneWidget);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(SettingsScreen)),
      );

      // Switch Day -> Dark -> Device -> Dark and verify persistence
      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();
      expect(container.read(appSettingsProvider).themeMode, ThemeMode.dark);
      expect((await AppSettingsState.loadFromPrefs()).themeMode, ThemeMode.dark);

      await tester.tap(find.text('Device'));
      await tester.pumpAndSettle();
      expect(container.read(appSettingsProvider).themeMode, ThemeMode.system);
      expect(
        (await AppSettingsState.loadFromPrefs()).themeMode,
        ThemeMode.system,
      );

      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();

      // Return to shell in Dark Mode and inspect all 5 tabs cleanly
      await tester.pageBack();
      await tester.pumpAndSettle();
      for (final tab in ['Goals', 'To-Do', 'Practice', 'Profile', 'Home']) {
        await tester.tap(
          find.descendant(
            of: find.byType(NavigationBar),
            matching: find.text(tab),
          ),
        );
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
    },
  );

  // =========================================================================
  // 11. Smart Daily Streak & Shared-Goal Notification System
  // =========================================================================
  testWidgets(
    'QA 11: Smart daily streak reminders use dynamic copy and reschedule for tomorrow once daily progress is logged',
    (tester) async {
      // Dynamic copy checks
      expect(
        NotificationService.buildSmartStreakCopy(streak: 0),
        'Complete your daily streak!',
      );
      expect(
        NotificationService.buildSmartStreakCopy(streak: 7),
        "Don't lose your 7-day streak!",
      );
      expect(
        NotificationService.buildSmartStreakCopy(
          streak: 7,
          activePartnerName: 'Sam Rivera',
        ),
        "Don't let Sam Rivera down! Keep your shared goal streak going.",
      );

      final storage = _QaTokenStorage();
      final notif = _QaNotificationService();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            secureTokenStorageProvider.overrideWithValue(storage),
            notificationServiceProvider.overrideWithValue(notif),
          ],
          child: const MaterialApp(home: SettingsScreen()),
        ),
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(SettingsScreen)),
      );
      // Clean state with 0 completed today + active Shared Goal
      container.read(authControllerProvider.notifier).state = AuthSessionState(
        status: AuthStatus.guest,
        account: AuthAccount.guest(),
        appState: FocusPathAppState.empty().copyWith(
          streak: 4,
          goals: const [
            GoalSummary(
              id: 'g-shared',
              title: 'Ship Together',
              isShared: true,
              sharedWith: SharedPartnerInfo(
                id: 'p1',
                name: 'Sam Rivera',
                username: 'sam',
              ),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      // Settings preview shows shared-goal friend message
      expect(
        find.text(
          "Don't let Sam Rivera down! Keep your shared goal streak going.",
        ),
        findsOneWidget,
      );

      // Sync before completing today -> completedToday == false
      await container
          .read(authControllerProvider.notifier)
          .syncSmartDailyStreakReminder();
      expect(notif.lastStreakCompletedToday, isFalse);
      expect(notif.lastStreakPartnerName, 'Sam Rivera');

      // Completing a daily task automatically logs today & reschedules for tomorrow (completedToday == true)
      await container.read(authControllerProvider.notifier).addDailyTask('Focus');
      await container.read(authControllerProvider.notifier).toggleDailyTask(0, true);
      await tester.pumpAndSettle();
      expect(notif.lastStreakCompletedToday, isTrue);

      // Toggling daily streak reminder Switch OFF cancels notification cleanly
      await tester.tap(find.byType(Switch).first);
      await tester.pumpAndSettle();
      expect(notif.lastStreakEnabled, isFalse);
      expect(notif.dailyStreakCancelCalls, greaterThanOrEqualTo(1));
    },
  );

  // =========================================================================
  // 12. Duolingo-Style Tiered Trophy Shelf & Pin-to-Profile Badge
  // =========================================================================
  testWidgets(
    'QA 12: Trophy Shelf evaluates tiered badges, excludes abandoned focus exits from Iron Focus, and pins badge to Profile',
    (tester) async {
      _setPhoneViewport(tester, const Size(360, 800));
      final storage = _QaTokenStorage();

      final richState = FocusPathAppState.empty().copyWith(
        streak: 8, // Silver Streak Flame (>= 7)
        xp: 420, // Silver XP Olympian (>= 350)
        focusSessions: 1, // Bronze Iron Focus (>= 1)
        activeDays: const ['2026-12-22', '2026-12-23', '2026-12-24'],
        habits: const {'social': true, 'errands': false, 'sleep': true, 'break': false},
        todos: const [
          {'id': 't1', 'title': 'A', 'done': true},
          {'id': 't2', 'title': 'B', 'done': true},
          {'id': 't3', 'title': 'C', 'done': true},
        ],
        history: const [
          {'type': 'focus', 'title': 'Real 00:00', 'date': '2026-12-24', 'minutes': 25, 'xp': 10},
          {'type': 'focus_abandoned', 'title': 'Quit early', 'date': '2026-12-24', 'minutes': 50, 'xp': 0, 'completed': false, 'abandoned': true},
        ],
      );

      final report = ProgressionBadgeEvaluator.evaluate(richState);
      expect(report.badgeById('streak_flame')?.tier, BadgeTier.silver);
      expect(report.badgeById('xp_olympian')?.tier, BadgeTier.silver);
      expect(report.badgeById('iron_focus')?.tier, BadgeTier.bronze);
      expect(report.badgeById('iron_focus')?.currentValue, 1);
      expect(report.badgeById('task_crusher')?.tier, BadgeTier.bronze);
      // Personal record longestFocusMinutes ignores abandoned 50m entry!
      expect(report.records.longestFocusMinutes, 25);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            secureTokenStorageProvider.overrideWithValue(storage),
            notificationServiceProvider.overrideWithValue(_QaNotificationService()),
          ],
          child: const MaterialApp(home: Scaffold(body: ProfileScreen())),
        ),
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ProfileScreen)),
      );
      container.read(authControllerProvider.notifier).state = AuthSessionState(
        status: AuthStatus.guest,
        account: AuthAccount.guest(),
        appState: richState,
      );
      await tester.pumpAndSettle();

      // Scroll to Trophy Shelf, tap Streak Flame, and pin it to profile
      await _scrollTo(tester, find.text('Streak Flame'));
      await tester.tap(find.text('Streak Flame'));
      await tester.pumpAndSettle();
      expect(find.text('Pin to profile'), findsOneWidget);

      await tester.tap(find.text('Pin to profile'));
      await tester.pumpAndSettle();

      expect(
        container
            .read(authControllerProvider)
            .appState
            .toJson()['pinnedBadgeId'],
        'streak_flame',
      );
      await tester.drag(find.byType(ListView).first, const Offset(0, 600));
      await tester.pumpAndSettle();
      expect(find.text('Streak Flame · Silver'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  // =========================================================================
  // 13. Chibi Dragonfly Mascot & Session Completion Celebrations
  // =========================================================================
  testWidgets(
    'QA 13: Chibi dragonfly mascot supports 5 random gestures, reduced motion, and celebrates Practice & natural Focus 00:00 completions',
    (tester) async {
      _setPhoneViewport(tester, const Size(360, 800));

      // Verify all 5 gestures have encouraging headlines & varied lines
      expect(MascotGesture.values.length, 5);
      final seeded = math.Random(42);
      final pickedGestures = <MascotGesture>{};
      for (var i = 0; i < 40; i++) {
        final g = MascotGesture.pickRandom(seeded);
        pickedGestures.add(g);
        expect(g.headline.isNotEmpty, isTrue);
        expect(g.pickLine(seeded).isNotEmpty, isTrue);
      }
      expect(pickedGestures.length, 5);

      // Verify reduced-motion MediaQuery renders mascot cleanly without active ticker
      await tester.pumpWidget(
        const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: MaterialApp(
            home: Scaffold(
              body: Center(
                child: FocusMascotWidget(
                  size: 112,
                  gesture: MascotGesture.doubleThumbsUp,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(FocusMascotWidget), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Verify Practice completion triggers chibi dragonfly celebration overlay
      final storage = _QaTokenStorage();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            secureTokenStorageProvider.overrideWithValue(storage),
            notificationServiceProvider
                .overrideWithValue(_QaNotificationService()),
            ambientAudioServiceProvider
                .overrideWithValue(_QaAmbientAudioService()),
          ],
          child: const MaterialApp(home: Scaffold(body: PracticeScreen())),
        ),
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(PracticeScreen)),
      );
      await container.read(authControllerProvider.notifier).continueAsGuest();
      await container.read(authControllerProvider.notifier).createPractice(
            title: 'Celebrate This Drill',
            duration: 25,
          );
      await tester.pumpAndSettle();

      await _scrollTo(tester, find.text('Celebrate This Drill'));
      final drillCard = find
          .ancestor(
            of: find.text('Celebrate This Drill'),
            matching: find.byType(Container),
          )
          .first;
      final markBtn = find.descendant(
        of: drillCard,
        matching: find.text('Mark completed'),
      );
      await _scrollTo(tester, markBtn);
      await tester.tap(markBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.text('PRACTICE COMPLETE'), findsOneWidget);
      expect(find.byType(FocusMascotWidget), findsOneWidget);
      expect(find.text('Keep going'), findsOneWidget);

      await tester.tap(find.text('Keep going'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('PRACTICE COMPLETE'), findsNothing);

      // Verify celebration overlay renders cleanly in Dark Mode at 360x800
      await tester.pumpWidget(
        MaterialApp(
          theme: FocusPathTheme.dark(useGoogleFonts: false),
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () => showMascotCelebrationOverlay(
                  context,
                  sessionLabel: 'Focus session complete',
                  xpEarned: 15,
                  taskTitle: 'Deep Focus Block',
                  forcedGesture: MascotGesture.victorySpinSalute,
                ),
                child: const Text('Show Celebration'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Show Celebration'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('Mission accomplished!'), findsOneWidget);
      expect(find.text('+15 XP earned'), findsOneWidget);
      expect(find.byType(FocusMascotWidget), findsOneWidget);
      await tester.tap(find.text('Keep going'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(tester.takeException(), isNull);
    },
  );

  // =========================================================================
  // 14. Duolingo-Style Layered Vector Avatar Maker & Web-Safe Persistence
  // =========================================================================
  testWidgets(
    'QA 14: Avatar Maker customizes, randomizes, persists customAvatar JSON while keeping web-safe fallback avatar',
    (tester) async {
      _setPhoneViewport(tester, const Size(360, 800));

      // Unit check JSON serialization & clamping
      const initial = CustomAvatarConfig(
        skinToneIndex: 2,
        faceShapeIndex: 1,
        hairStyleIndex: 3,
        hairColorIndex: 4,
        eyeStyleIndex: 2,
        accessoryIndex: 4,
        outfitStyleIndex: 3,
        outfitColorIndex: 1,
        backgroundColorIndex: 5,
      );
      expect(CustomAvatarConfig.tryFromJson(initial.toJson()), initial);
      final clamped = CustomAvatarConfig.tryFromJson({'skin': 999, 'acc': -5});
      expect(clamped?.skinToneIndex, CustomAvatarConfig.skinTones.length - 1);
      expect(clamped?.accessoryIndex, 0);

      final storage = _QaTokenStorage();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            secureTokenStorageProvider.overrideWithValue(storage),
            notificationServiceProvider
                .overrideWithValue(_QaNotificationService()),
          ],
          child: MaterialApp(
            theme: FocusPathTheme.dark(useGoogleFonts: false),
            home: const Scaffold(body: ProfileScreen()),
          ),
        ),
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ProfileScreen)),
      );
      await container.read(authControllerProvider.notifier).continueAsGuest();
      await tester.pumpAndSettle();

      // Open Edit profile -> switch to Create Custom Avatar tab
      await tester.tap(find.text('Edit profile'));
      await tester.pumpAndSettle();

      await _scrollTo(tester, find.text('Create Custom Avatar'));
      await tester.tap(find.text('Create Custom Avatar'));
      await tester.pumpAndSettle();

      expect(find.text('Custom Avatar Maker'), findsOneWidget);
      expect(find.byType(CustomAvatarEditor), findsOneWidget);

      // Select Gear -> Wizard Hat, then Randomize
      await _scrollTo(tester, find.text('Gear'));
      await tester.tap(find.text('Gear'));
      await tester.pumpAndSettle();
      await _scrollTo(tester, find.text('Wizard Hat'));
      await tester.tap(find.text('Wizard Hat'));
      await tester.pumpAndSettle();

      await _scrollTo(tester, find.text('Randomize'));
      await tester.tap(find.text('Randomize'));
      await tester.pumpAndSettle();

      // Save profile -> customAvatar persists AND profile.avatar remains web-safe preset
      await _scrollTo(tester, find.text('Save profile'));
      await tester.tap(find.text('Save profile'));
      await tester.pumpAndSettle();

      final savedProfile =
          container.read(authControllerProvider).appState.profile;
      expect(savedProfile.customAvatar, isNotNull);
      expect(savedProfile.avatar.trim().isNotEmpty, isTrue);
      final profileJson = container
          .read(authControllerProvider)
          .appState
          .toJson()['profile'] as Map<String, dynamic>;
      expect(profileJson['customAvatar'], isA<Map<String, dynamic>>());
      expect(profileJson['avatar'], isA<String>());
      final profileScroll = find
          .descendant(
            of: find.byType(ListView).first,
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.byType(CustomAvatarRenderer),
        -250,
        scrollable: profileScroll,
      );
      await tester.pumpAndSettle();
      expect(find.byType(CustomAvatarRenderer), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  // =========================================================================
  // 15. Conditional Shared-Goal Buddy Pose on Home Screen (Light & Dark 360x800)
  // =========================================================================
  for (final isDark in const [false, true]) {
    testWidgets(
      'QA 15: Home Buddy Banner appears ONLY when active goal is a Shared Goal (${isDark ? "Dark" : "Light"} 360x800)',
      (tester) async {
        _setPhoneViewport(tester, const Size(360, 800));
        final storage = _QaTokenStorage();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              secureTokenStorageProvider.overrideWithValue(storage),
              partnerRepositoryProvider
                  .overrideWithValue(_QaPartnerRepository(storage)),
              notificationServiceProvider
                  .overrideWithValue(_QaNotificationService()),
            ],
            child: MaterialApp(
              theme: isDark
                  ? FocusPathTheme.dark(useGoogleFonts: false)
                  : FocusPathTheme.light(useGoogleFonts: false),
              home: Scaffold(
                body: HomeScreen(
                  onNavigateToTab: (_) {},
                  onOpenDailyPlan: () {},
                ),
              ),
            ),
          ),
        );
        final container = ProviderScope.containerOf(
          tester.element(find.byType(HomeScreen)),
        );

        // 1. Solo (non-shared) active goal -> Buddy Banner MUST NOT appear
        container.read(authControllerProvider.notifier).state =
            AuthSessionState(
          status: AuthStatus.guest,
          account: AuthAccount.guest(),
          appState: FocusPathAppState.empty().copyWith(
            activeGoalId: 'g-solo',
            goals: const [
              GoalSummary(
                id: 'g-solo',
                title: 'Solo Deep Work',
                isShared: false,
              ),
            ],
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.byType(SharedGoalBuddyBanner), findsNothing);
        expect(find.text('STUDY BUDDIES'), findsNothing);

        // 2. Active Shared Goal with Study Partner -> Buddy Banner + Mascot + both avatars appear!
        container.read(authControllerProvider.notifier).state =
            AuthSessionState(
          status: AuthStatus.guest,
          account: AuthAccount.guest(),
          appState: FocusPathAppState.empty().copyWith(
            profile: const UserProfileState(
              name: 'You',
              avatar: '🦊',
              customAvatar: CustomAvatarConfig(accessoryIndex: 1),
            ),
            activeGoalId: 'g-shared',
            goals: const [
              GoalSummary(
                id: 'g-shared',
                title: 'Ace Algorithms Together',
                isShared: true,
                sharedWeeklyXp: 185,
                partnerStreak: 6,
                sharedWith: SharedPartnerInfo(
                  id: 'friend-1',
                  name: 'Sam Rivera',
                  username: 'samstudy',
                  avatar: '🦉',
                ),
              ),
            ],
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.byType(SharedGoalBuddyBanner), findsOneWidget);
        expect(find.text('STUDY BUDDIES'), findsOneWidget);
        expect(find.text('Ace Algorithms Together'), findsOneWidget);
        expect(find.text('With Sam Rivera'), findsOneWidget);
        expect(find.text('6d partner streak'), findsOneWidget);
        expect(find.byType(FocusMascotWidget), findsOneWidget);
        expect(find.byType(CustomAvatarRenderer), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  // =========================================================================
  // 16. Batch 3: Home-Screen Widget 5-Mood Engine, Serialization & 3-Provider Sync
  // =========================================================================
  test(
    'QA 16: Home-Screen Widget resolves all 5 dragonfly moods, shared-goal nudges, 7-day mask, and syncs all 3 Android providers',
    () async {
      // 1. All 5 mood states across time-of-day & completion status
      expect(
        FocusWidgetSnapshot.resolveMood(
          completedToday: true,
          streak: 5,
          hourOfDay: 23,
        ),
        FocusWidgetMood.happy,
      );
      expect(
        FocusWidgetSnapshot.resolveMood(
          completedToday: false,
          streak: 5,
          hourOfDay: 10,
        ),
        FocusWidgetMood.hopeful,
      );
      expect(
        FocusWidgetSnapshot.resolveMood(
          completedToday: false,
          streak: 5,
          hourOfDay: 19,
        ),
        FocusWidgetMood.stern,
      );
      expect(
        FocusWidgetSnapshot.resolveMood(
          completedToday: false,
          streak: 5,
          hourOfDay: 22,
        ),
        FocusWidgetMood.urgent,
      );
      expect(
        FocusWidgetSnapshot.resolveMood(
          completedToday: false,
          streak: 0,
          hourOfDay: 23,
        ),
        FocusWidgetMood.sad,
      );

      // 2. Dynamic captions without partner
      expect(
        FocusWidgetSnapshot.resolveCaption(
          mood: FocusWidgetMood.happy,
          streak: 6,
        ),
        'Focus locked in! Streak safe!',
      );
      expect(
        FocusWidgetSnapshot.resolveCaption(
          mood: FocusWidgetMood.hopeful,
          streak: 6,
        ),
        'Ready to focus?',
      );
      expect(
        FocusWidgetSnapshot.resolveCaption(
          mood: FocusWidgetMood.stern,
          streak: 6,
        ),
        "Don't lose your 6-day streak!",
      );
      expect(
        FocusWidgetSnapshot.resolveCaption(
          mood: FocusWidgetMood.urgent,
          streak: 6,
        ),
        'Last chance! Save your 6-day streak!',
      );
      expect(
        FocusWidgetSnapshot.resolveCaption(
          mood: FocusWidgetMood.sad,
          streak: 0,
        ),
        'Tap to spark your streak!',
      );

      // 3. Shared Goal partner nudge override
      expect(
        FocusWidgetSnapshot.resolveCaption(
          mood: FocusWidgetMood.stern,
          streak: 6,
          partnerName: 'Sam Rivera',
        ),
        "Don't let Sam Rivera down!",
      );
      expect(
        FocusWidgetSnapshot.resolveCaption(
          mood: FocusWidgetMood.urgent,
          streak: 6,
          partnerName: 'Sam Rivera',
        ),
        "Last chance! Don't let Sam Rivera down!",
      );

      // 4. Snapshot serialization, 7-day M-S mask, daily progress & top suggested practice
      // 2026-12-24 is a Thursday (Mon=21, Tue=22, Wed=23, Thu=24)
      final thursdayEvening = DateTime(2026, 12, 24, 19, 30);
      final appState = FocusPathAppState.empty().copyWith(
        streak: 9,
        xp: 510,
        activeDays: const ['2026-12-21', '2026-12-23'], // Mon (bit 0) + Wed (bit 2)
        daily: const DailyPlanState(
          tasks: [
            DailyTaskItem(text: 'Draft outline', done: true),
            DailyTaskItem(text: 'Solve 2 problems', done: false),
          ],
        ),
        practices: const [
          {
            'id': 'p-next',
            'title': 'Dynamic Programming Drill',
            'duration': 35,
            'done': false,
            'date': '2026-12-24',
          },
        ],
        activeGoalId: 'g-shared',
        goals: const [
          GoalSummary(
            id: 'g-shared',
            title: 'Master DSA',
            isShared: true,
            sharedWith: SharedPartnerInfo(
              id: 'u2',
              name: 'Sam Rivera',
              username: 'sam',
              avatar: '🦉',
            ),
          ),
        ],
      );

      final savedEntries = <String, Object?>{};
      final updatedProviders = <String>[];
      final syncService = HomeWidgetSyncService(
        saveData: (k, v) async {
          savedEntries[k] = v;
          return true;
        },
        updateProvider: (name) async {
          updatedProviders.add(name);
          return true;
        },
      );

      final snapshot = await syncService.syncFromAppState(
        appState,
        now: thursdayEvening,
        forceRun: true,
      );

      expect(snapshot.mood, FocusWidgetMood.stern);
      expect(snapshot.caption, "Don't let Sam Rivera down!");
      expect(snapshot.weekDotsMask, (1 << 0) | (1 << 2));
      expect(snapshot.dailyProgressPct, 33); // 1 of 3 today items done (2 daily + 1 practice)
      expect(snapshot.suggestedTitle, 'Dynamic Programming Drill');
      expect(snapshot.suggestedMinutes, 35);
      expect(savedEntries['fp_streak'], 9);
      expect(savedEntries['fp_xp'], 510);
      expect(savedEntries['fp_partner_name'], 'Sam Rivera');
      expect(savedEntries['fp_suggested_task_id'], 'p-next');
      expect(savedEntries['fp_suggested_task_type'], 'practice');
      expect(
        updatedProviders,
        HomeWidgetSyncService.androidWidgetProviders,
      );
      expect(updatedProviders.length, 3);
      for (final provider in updatedProviders) {
        expect(provider, startsWith('com.reveriesoft.focuspath.widget.'));
      }
    },
  );

  // =========================================================================
  // 17. Batch 3: Large Widget "Start Focus" Deep Link -> FocusShieldScreen
  // =========================================================================
  testWidgets(
    'QA 17: Focus widget deep link parses URI and launches FocusShieldScreen with task & duration',
    (tester) async {
      _setPhoneViewport(tester, const Size(360, 800));

      // Unit checks for URI parsing
      expect(FocusDeepLinkPayload.tryParse(null), isNull);
      expect(
        FocusDeepLinkPayload.tryParse(Uri.parse('focuspath://home')),
        isNull,
      );
      final parsed = FocusDeepLinkPayload.tryParse(
        Uri.parse(
          'focuspath://focus?title=Algorithms%20Drill&minutes=30&taskId=p1&taskType=practice',
        ),
      );
      expect(parsed, isNotNull);
      expect(parsed!.title, 'Algorithms Drill');
      expect(parsed.durationMinutes, 30);
      expect(parsed.linkedItemId, 'p1');
      expect(parsed.linkedItemType, 'practice');

      final deepLinkStream = StreamController<Uri?>.broadcast();
      addTearDown(deepLinkStream.close);

      final storage = _QaTokenStorage();
      final widgetSync = HomeWidgetSyncService(
        saveData: (_, _) async => true,
        updateProvider: (_) async => true,
        getInitialUri: () async => null,
        widgetClickStream: deepLinkStream.stream,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            secureTokenStorageProvider.overrideWithValue(storage),
            partnerRepositoryProvider
                .overrideWithValue(_QaPartnerRepository(storage)),
            notificationServiceProvider
                .overrideWithValue(_QaNotificationService()),
            focusShieldLockServiceProvider
                .overrideWithValue(_QaLockService()),
            ambientAudioServiceProvider
                .overrideWithValue(_QaAmbientAudioService()),
            homeWidgetSyncServiceProvider.overrideWithValue(widgetSync),
          ],
          child: MaterialApp(
            theme: FocusPathTheme.light(useGoogleFonts: false),
            home: const MainShellScreen(),
          ),
        ),
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(MainShellScreen)),
      );
      await container.read(authControllerProvider.notifier).continueAsGuest();
      await tester.pumpAndSettle();

      // Emit warm-launch widget click URI from Large Focus Dashboard's "Start Focus" button
      deepLinkStream.add(
        Uri.parse(
          'focuspath://focus?title=Algorithms%20Drill&minutes=30&taskId=p1&taskType=practice',
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(FocusShieldScreen), findsOneWidget);
      expect(find.text('Algorithms Drill'), findsOneWidget);
      expect(find.text('30:00'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  // =========================================================================
  // 18. Batch 3: Google Calendar Export Wiring on To-Do, Practice & Daily Plan
  // =========================================================================
  testWidgets(
    'QA 18: Google Calendar export builds accurate events and triggers cleanly from To-Do, Practice, and Daily Plan at 360x800 (Light & Dark)',
    (tester) async {
      _setPhoneViewport(tester, const Size(360, 800));
      final exportedEvents = <Event>[];
      final calendarService = CalendarExportService(
        addEvent: (event) async {
          exportedEvents.add(event);
          return true;
        },
      );

      // 1. Unit verify event builder with explicit date/time/duration/notes
      final explicit = calendarService.buildEvent(
        title: 'System Design Practice',
        dateStr: '2026-12-26',
        timeStr: '14:30',
        durationMinutes: 45,
        notes: 'Sketch sharding diagram',
        categoryLabel: 'Practice Session',
        now: DateTime(2026, 12, 24, 10, 7),
      );
      expect(explicit.title, 'System Design Practice');
      expect(explicit.startDate, DateTime(2026, 12, 26, 14, 30));
      expect(explicit.endDate, DateTime(2026, 12, 26, 15, 15));
      expect(explicit.description, contains('Practice Session'));
      expect(explicit.description, contains('Sketch sharding diagram'));

      // 2. To-Do screen (Light mode, 360x800) -> tap "Add to Calendar"
      final storage = _QaTokenStorage();
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            secureTokenStorageProvider.overrideWithValue(storage),
            notificationServiceProvider
                .overrideWithValue(_QaNotificationService()),
            calendarExportServiceProvider.overrideWithValue(calendarService),
          ],
          child: MaterialApp(
            theme: FocusPathTheme.light(useGoogleFonts: false),
            home: const Scaffold(body: TodosScreen()),
          ),
        ),
      );
      var container = ProviderScope.containerOf(
        tester.element(find.byType(TodosScreen)),
      );
      await container.read(authControllerProvider.notifier).continueAsGuest();
      await container.read(authControllerProvider.notifier).createTodo(
            title: 'Export Me To Calendar',
            duration: 30,
            time: '16:00',
            notes: 'Bring notes',
          );
      await tester.pumpAndSettle();

      await _scrollTo(tester, find.text('Export Me To Calendar'));
      final todoCard = find
          .ancestor(
            of: find.text('Export Me To Calendar'),
            matching: find.byType(Dismissible),
          )
          .first;
      final todoCalBtn = find.descendant(
        of: todoCard,
        matching: find.text('Add to Calendar'),
      );
      await _scrollTo(tester, todoCalBtn);
      await tester.tap(todoCalBtn);
      await tester.pumpAndSettle();

      expect(exportedEvents.length, 1);
      expect(exportedEvents.last.title, 'Export Me To Calendar');
      expect(
        exportedEvents.last.endDate
            .difference(exportedEvents.last.startDate)
            .inMinutes,
        30,
      );
      expect(tester.takeException(), isNull);

      // 3. Practice screen (Dark mode, 360x800) -> tap "Add to Calendar"
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            secureTokenStorageProvider.overrideWithValue(storage),
            notificationServiceProvider
                .overrideWithValue(_QaNotificationService()),
            calendarExportServiceProvider.overrideWithValue(calendarService),
          ],
          child: MaterialApp(
            theme: FocusPathTheme.dark(useGoogleFonts: false),
            home: const Scaffold(body: PracticeScreen()),
          ),
        ),
      );
      container = ProviderScope.containerOf(
        tester.element(find.byType(PracticeScreen)),
      );
      await container.read(authControllerProvider.notifier).continueAsGuest();
      await container.read(authControllerProvider.notifier).createPractice(
            title: 'Timed Essay Practice',
            duration: 40,
            time: '18:00',
          );
      await tester.pumpAndSettle();

      await _scrollTo(tester, find.text('Timed Essay Practice'));
      final practiceCard = find
          .ancestor(
            of: find.text('Timed Essay Practice'),
            matching: find.byType(Container),
          )
          .first;
      final practiceCalBtn = find.descendant(
        of: practiceCard,
        matching: find.text('Add to Calendar'),
      );
      await _scrollTo(tester, practiceCalBtn);
      await tester.tap(practiceCalBtn);
      await tester.pumpAndSettle();

      expect(exportedEvents.length, 2);
      expect(exportedEvents.last.title, 'Timed Essay Practice');
      expect(
        exportedEvents.last.endDate
            .difference(exportedEvents.last.startDate)
            .inMinutes,
        40,
      );
      expect(tester.takeException(), isNull);

      // 4. Daily Plan screen (Dark mode, 360x800) -> tap calendar icon on daily task
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            secureTokenStorageProvider.overrideWithValue(storage),
            notificationServiceProvider
                .overrideWithValue(_QaNotificationService()),
            ambientAudioServiceProvider
                .overrideWithValue(_QaAmbientAudioService()),
            calendarExportServiceProvider.overrideWithValue(calendarService),
          ],
          child: MaterialApp(
            theme: FocusPathTheme.dark(useGoogleFonts: false),
            home: const DailyPlanScreen(),
          ),
        ),
      );
      container = ProviderScope.containerOf(
        tester.element(find.byType(DailyPlanScreen)),
      );
      await container.read(authControllerProvider.notifier).continueAsGuest();
      await tester.pumpAndSettle();

      // Guest sample state comes pre-seeded with 3 daily priorities; remove slot 0 then add our custom task
      if (container
              .read(authControllerProvider)
              .appState
              .daily
              .tasks
              .length >=
          3) {
        await container.read(authControllerProvider.notifier).removeDailyTask(0);
      }
      await container
          .read(authControllerProvider.notifier)
          .addDailyTask('Daily Deep Work Block');
      await tester.pumpAndSettle();

      final dailyRow = find
          .ancestor(
            of: find.text('Daily Deep Work Block'),
            matching: find.byType(Row),
          )
          .first;
      final dailyCalIcon = find.descendant(
        of: dailyRow,
        matching: find.byTooltip('Add to Calendar'),
      );
      await _scrollTo(tester, dailyCalIcon);
      await tester.tap(dailyCalIcon);
      await tester.pumpAndSettle();

      expect(exportedEvents.length, 3);
      expect(exportedEvents.last.title, 'Daily Deep Work Block');

      // Also verify Focus Shield Timer card's Add-to-Calendar button
      final blockCalIcon = find.byTooltip('Add focus block to Calendar');
      await _scrollTo(tester, blockCalIcon);
      await tester.tap(blockCalIcon);
      await tester.pumpAndSettle();
      expect(exportedEvents.length, 4);
      expect(tester.takeException(), isNull);
    },
  );

  // =========================================================================
  // 19. Zero Illogical Checkboxes Across Goals & All 7 Stages + Highlighted 3 Milestones
  // =========================================================================
  for (final isDark in const [false, true]) {
    testWidgets(
      'QA 19: Zero checkboxes on Goals & all 7 Roadmap stages; 3 Milestones highlighted with sequential locking (${isDark ? "Dark" : "Light"} 360x800)',
      (tester) async {
        _setPhoneViewport(tester, const Size(360, 800));
        final storage = _QaTokenStorage();
        final theme = isDark
            ? FocusPathTheme.dark(useGoogleFonts: false)
            : FocusPathTheme.light(useGoogleFonts: false);

        final unlockedAllGoal = const GoalSummary(
          id: 'g-m',
          title: 'Build Real Flutter Mastery',
          shortMilestone: 'Ship first working screen',
          midMilestone: 'Complete state management module',
          longMilestone: 'Launch production Android app',
          shortProgress: 100,
          midProgress: 20, // Mid unlocked (short == 100), Long locked (mid < 40)
          longProgress: 0,
          completedStages: [0, 1, 2],
        );

        // 1. Goals screen: 3 prominent highlighted milestone tiles + zero Checkbox widgets
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              secureTokenStorageProvider.overrideWithValue(storage),
              aiRepositoryProvider.overrideWithValue(_QaAiRepository(storage)),
              partnerRepositoryProvider
                  .overrideWithValue(_QaPartnerRepository(storage)),
              notificationServiceProvider
                  .overrideWithValue(_QaNotificationService()),
            ],
            child: MaterialApp(
              theme: theme,
              home: Scaffold(body: GoalsScreen(onNavigateToTab: (_) {})),
            ),
          ),
        );
        var container = ProviderScope.containerOf(
          tester.element(find.byType(GoalsScreen)),
        );
        container.read(authControllerProvider.notifier).state =
            AuthSessionState(
          status: AuthStatus.guest,
          account: AuthAccount.guest(),
          appState: FocusPathAppState.empty().copyWith(
            activeGoalId: unlockedAllGoal.id,
            goals: [unlockedAllGoal],
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(Checkbox), findsNothing);
        expect(find.byType(CheckboxListTile), findsNothing);
        await _scrollTo(tester, find.text('MILESTONE 1 OF 3'));
        expect(find.text('MILESTONE 1 OF 3'), findsOneWidget);
        expect(find.text('Completed'), findsOneWidget);
        await _scrollTo(tester, find.text('MILESTONE 2 OF 3'));
        expect(find.text('AI Actions'), findsOneWidget);
        await _scrollTo(tester, find.text('MILESTONE 3 OF 3'));
        expect(find.text('Locked'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // 2. All 7 Roadmap Stages (indices 0..6): zero Checkbox widgets & zero overflows
        final allStagesUnlockedGoal = unlockedAllGoal.copyWith(
          midProgress: 70,
          completedStages: const [0, 1, 2, 3, 4, 5, 6],
        );
        for (var idx = 0; idx < 7; idx++) {
          await tester.pumpWidget(
            ProviderScope(
              key: UniqueKey(),
              overrides: [
                secureTokenStorageProvider.overrideWithValue(storage),
                aiRepositoryProvider
                    .overrideWithValue(_QaAiRepository(storage)),
                notificationServiceProvider
                    .overrideWithValue(_QaNotificationService()),
              ],
              child: MaterialApp(
                theme: theme,
                home: StageLessonScreen(
                  stageIndex: idx,
                  nowOverride: DateTime(2026, 12, 26, 11, 0), // Saturday
                ),
              ),
            ),
          );
          container = ProviderScope.containerOf(
            tester.element(find.byType(StageLessonScreen)),
          );
          container.read(authControllerProvider.notifier).state =
              AuthSessionState(
            status: AuthStatus.guest,
            account: AuthAccount.guest(),
            appState: FocusPathAppState.empty().copyWith(
              activeGoalId: allStagesUnlockedGoal.id,
              goals: [allStagesUnlockedGoal],
            ),
          );
          await tester.pumpAndSettle();

          expect(find.byType(Checkbox), findsNothing);
          expect(find.byType(CheckboxListTile), findsNothing);
          expect(find.textContaining('/3 checked'), findsNothing);
          expect(tester.takeException(), isNull);
        }
      },
    );
  }

  // =========================================================================
  // 20. Stage 4 Strict Sequential Auto-Unlock (2 Practices -> 4 To-Dos -> Focus Timer -> Reflection -> Stage 5 AI)
  // =========================================================================
  testWidgets(
    'QA 20: Stage 4 auto-unlocks 2 Practices -> 4 To-Dos -> Time Block Focus Timer -> Quick Reflection -> feeds Stage 5 AI break rule',
    (tester) async {
      _setPhoneViewport(tester, const Size(360, 800));
      final storage = _QaTokenStorage();

      // Unit verify sequential auto-unlock progression states
      final s0 = Stage4AutoProgress.fromAppState(FocusPathAppState.empty());
      expect(s0.step1Unlocked, isTrue);
      expect(s0.step1Done, isFalse);
      expect(s0.step2Unlocked, isFalse);
      expect(s0.step3Unlocked, isFalse);
      expect(s0.reflectionUnlocked, isFalse);

      // Even if user already has 4 done todos, Step 2 stays locked until 2 practices done!
      final todosOnly = FocusPathAppState.empty().copyWith(
        todos: List.generate(
          4,
          (i) => {'id': 't$i', 'title': 'Task $i', 'done': true},
        ),
      );
      expect(Stage4AutoProgress.fromAppState(todosOnly).step2Unlocked, isFalse);

      // Mount Stage 4 screen with 0 actions -> Step 2, Step 3 & Reflection locked
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            secureTokenStorageProvider.overrideWithValue(storage),
            aiRepositoryProvider.overrideWithValue(_QaAiRepository(storage)),
            notificationServiceProvider
                .overrideWithValue(_QaNotificationService()),
          ],
          child: MaterialApp(
            theme: FocusPathTheme.light(useGoogleFonts: false),
            home: const StageLessonScreen(stageIndex: 3),
          ),
        ),
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(StageLessonScreen)),
      );
      final goal = const GoalSummary(
        id: 'g4',
        title: 'Master Algorithms',
        shortProgress: 100,
        midProgress: 50,
      );
      container.read(authControllerProvider.notifier).state = AuthSessionState(
        status: AuthStatus.guest,
        account: AuthAccount.guest(),
        appState: FocusPathAppState.empty().copyWith(
          activeGoalId: goal.id,
          goals: [goal],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('0/2'), findsOneWidget);
      expect(find.text('THE TIME BLOCK METHOD'), findsNothing);
      expect(find.byType(TextField), findsNothing); // Reflection locked!

      // Step 1 -> complete 2 real Practices -> Step 2 unlocks (0/4)
      container.read(authControllerProvider.notifier).state = AuthSessionState(
        status: AuthStatus.guest,
        account: AuthAccount.guest(),
        appState: container.read(authControllerProvider).appState.copyWith(
          practices: const [
            {'id': 'p1', 'title': 'Drill 1', 'done': true},
            {'id': 'p2', 'title': 'Drill 2', 'done': true},
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('2/2'), findsOneWidget);
      expect(find.text('0/4'), findsOneWidget);
      expect(find.text('THE TIME BLOCK METHOD'), findsNothing);

      // Step 2 -> complete 4 real To-Dos -> Step 3 unlocks with Time Block Method intro!
      container.read(authControllerProvider.notifier).state = AuthSessionState(
        status: AuthStatus.guest,
        account: AuthAccount.guest(),
        appState: container.read(authControllerProvider).appState.copyWith(
          todos: const [
            {'id': 't1', 'title': 'T1', 'done': true},
            {'id': 't2', 'title': 'T2', 'done': true},
            {'id': 't3', 'title': 'T3', 'done': true},
            {'id': 't4', 'title': 'T4', 'done': true},
          ],
        ),
      );
      await tester.pumpAndSettle();
      await _scrollTo(tester, find.text('THE TIME BLOCK METHOD'));
      expect(find.text('THE TIME BLOCK METHOD'), findsOneWidget);
      expect(find.text('Launch Focus Timer'), findsOneWidget);
      expect(find.byType(TextField), findsNothing); // Reflection still locked until 1 Focus Timer 00:00!

      // Step 3 -> complete 1 natural Focus Shield 00:00 -> Quick Reflection unlocks!
      container.read(authControllerProvider.notifier).state = AuthSessionState(
        status: AuthStatus.guest,
        account: AuthAccount.guest(),
        appState: container.read(authControllerProvider).appState.copyWith(
          focusSessions: 1,
        ),
      );
      await tester.pumpAndSettle();
      await _scrollTo(tester, find.text('Save reflection for AI coaching'));
      expect(find.byType(TextField), findsOneWidget);

      await tester.enterText(
        find.byType(TextField),
        'My phone distracted me after 25 minutes.',
      );
      await tester.tap(find.text('Save reflection for AI coaching'));
      await tester.pumpAndSettle();

      final savedReflection =
          container.read(authControllerProvider).appState.stage4Reflection;
      expect(savedReflection, 'My phone distracted me after 25 minutes.');

      // Stage 5 (Protect Your Energy, index 5) AI Break Rule uses Stage 4 reflection!
      final breakRule = FocusCoachingEngine.buildDeterministicBreakRule(
        appState: container.read(authControllerProvider).appState,
      );
      expect(breakRule.toLowerCase(), contains('stage 4 reflection'));
      expect(breakRule.toLowerCase(), contains('phone'));
      expect(tester.takeException(), isNull);
    },
  );

  // =========================================================================
  // 21. Peak Focus Window Calculation & Focus Shield Personalized Refocus Coaching
  // =========================================================================
  testWidgets(
    'QA 21: Peak Focus detects best time of day and Focus Shield coaches with saved refreshActivity on Pause, 5m/25m Break, and Abandon',
    (tester) async {
      _setPhoneViewport(tester, const Size(360, 800));
      final storage = _QaTokenStorage();

      // Morning: 3 completed, 0 abandoned (100%)
      // Evening: 1 completed, 2 abandoned (33%)
      final timedState = FocusPathAppState.empty().copyWith(
        focusSessions: 4,
        extraFields: const {'refreshActivity': 'cold water & shoulder stretch'},
        history: const [
          {'type': 'focus', 'date': '2026-12-22', 'time': '08:30', 'minutes': 25},
          {'type': 'focus', 'date': '2026-12-23', 'time': '09:15', 'minutes': 30},
          {'type': 'practice', 'date': '2026-12-24', 'time': '10:00', 'minutes': 25},
          {'type': 'focus', 'date': '2026-12-22', 'time': '19:30', 'minutes': 25},
          {'type': 'focus_abandoned', 'date': '2026-12-23', 'time': '20:00', 'minutes': 10, 'abandoned': true},
          {'type': 'focus_abandoned', 'date': '2026-12-24', 'time': '20:15', 'minutes': 5, 'abandoned': true},
        ],
      );

      final peak = FocusCoachingEngine.analyzePeakFocusWindow(timedState);
      expect(peak.hasEnoughData, isTrue);
      expect(peak.peakWindow, DayPartWindow.morning);
      expect(peak.recommendation, contains('Morning'));
      expect(peak.recommendation, contains('08:00 – 11:30'));

      // Verify all 4 personalized refocus coaching contexts mention saved refreshActivity
      for (final ctx in RefocusContext.values) {
        final msg = FocusCoachingEngine.buildRefocusMessage(
          context: ctx,
          refreshActivity: 'cold water & shoulder stretch',
        );
        expect(msg, contains('cold water & shoulder stretch'));
      }

      // Mount FocusShieldScreen -> verify Pause, 5m Break, 25m Break, and Abandon show refreshActivity
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            secureTokenStorageProvider.overrideWithValue(storage),
            notificationServiceProvider
                .overrideWithValue(_QaNotificationService()),
            focusShieldLockServiceProvider.overrideWithValue(_QaLockService()),
            ambientAudioServiceProvider
                .overrideWithValue(_QaAmbientAudioService()),
          ],
          child: MaterialApp(
            theme: FocusPathTheme.light(useGoogleFonts: false),
            home: const FocusShieldScreen(
              taskTitle: 'System Design Block',
              durationMinutes: 25,
            ),
          ),
        ),
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(FocusShieldScreen)),
      );
      container.read(authControllerProvider.notifier).state = AuthSessionState(
        status: AuthStatus.guest,
        account: AuthAccount.guest(),
        appState: timedState,
      );
      await tester.pump();

      // 1. Pause -> shows REFOCUS COACH referencing saved refreshActivity
      await tester.tap(find.text('Pause session'));
      await tester.pump();
      expect(find.text('REFOCUS COACH'), findsOneWidget);
      expect(
        find.textContaining('cold water & shoulder stretch'),
        findsOneWidget,
      );

      // 2. Resume then start 5m break -> shows 5-minute coaching with refreshActivity
      await tester.ensureVisible(find.text('Resume session'));
      await tester.pump();
      await tester.tap(find.text('Resume session'));
      await tester.pump();
      await tester.ensureVisible(find.text('Take a 5m break'));
      await tester.pump();
      await tester.tap(find.text('Take a 5m break'));
      await tester.pump();
      expect(find.text('SHORT BREAK'), findsOneWidget);
      expect(find.text('05:00'), findsOneWidget);
      expect(
        find.textContaining('cold water & shoulder stretch'),
        findsOneWidget,
      );

      // 3. Return from 5m break -> start 25m break -> shows 25-minute recharge coaching
      await tester.ensureVisible(find.text('Back to focus block'));
      await tester.pump();
      await tester.tap(find.text('Back to focus block'));
      await tester.pump();
      await tester.ensureVisible(find.text('Take a 25m break'));
      await tester.pump();
      await tester.tap(find.text('Take a 25m break'));
      await tester.pump();
      expect(find.text('LONG BREAK (25M)'), findsOneWidget);
      expect(find.text('25:00'), findsOneWidget);
      expect(
        find.textContaining('cold water & shoulder stretch'),
        findsOneWidget,
      );

      // 4. Tap Abandon -> confirmation dialog displays personalized abandon coaching
      await tester.ensureVisible(find.text('End early / Abandon session'));
      await tester.pump();
      await tester.tap(find.text('End early / Abandon session'));
      await tester.pumpAndSettle();
      expect(find.text('Abandon focus session?'), findsOneWidget);
      expect(
        find.textContaining('Reset without guilt: step away for cold water & shoulder stretch'),
        findsOneWidget,
      );
      await tester.tap(find.text('Keep focusing'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  // =========================================================================
  // 22. Weekly Review Visual Charts (Zero Text Box) & Automated Weekend Review (Zero Checkbox/Text Box)
  // =========================================================================
  for (final isDark in const [false, true]) {
    testWidgets(
      'QA 22: Weekly Review renders focus charts with zero TextFields and Review & Improve renders Weekend Review with zero Checkboxes/TextFields (${isDark ? "Dark" : "Light"} 360x800)',
      (tester) async {
        _setPhoneViewport(tester, const Size(360, 800));
        final storage = _QaTokenStorage();
        final theme = isDark
            ? FocusPathTheme.dark(useGoogleFonts: false)
            : FocusPathTheme.light(useGoogleFonts: false);

        final weekState = FocusPathAppState.empty().copyWith(
          streak: 6,
          focusSessions: 3,
          activeDays: const ['2026-12-21', '2026-12-22', '2026-12-24'],
          activeGoalId: 'g-rev',
          goals: const [
            GoalSummary(
              id: 'g-rev',
              title: 'Ship Indie Android App',
              shortProgress: 100,
              midProgress: 65,
            ),
          ],
          history: const [
            {'type': 'focus', 'date': '2026-12-21', 'time': '09:00', 'minutes': 25},
            {'type': 'focus', 'date': '2026-12-22', 'time': '09:30', 'minutes': 40},
            {'type': 'practice', 'date': '2026-12-24', 'time': '10:00', 'minutes': 30},
            {'type': 'task', 'date': '2026-12-24', 'time': '10:45', 'minutes': 15},
            {'type': 'focus_abandoned', 'date': '2026-12-23', 'time': '21:30', 'minutes': 8, 'abandoned': true},
          ],
        );

        // 1. WeeklyReviewScreen: charts + stats, ZERO TextField, ZERO Checkbox
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              secureTokenStorageProvider.overrideWithValue(storage),
              notificationServiceProvider
                  .overrideWithValue(_QaNotificationService()),
            ],
            child: MaterialApp(
              theme: theme,
              home: WeeklyReviewScreen(
                nowOverride: DateTime(2026, 12, 24, 12, 0), // Thursday
              ),
            ),
          ),
        );
        var container = ProviderScope.containerOf(
          tester.element(find.byType(WeeklyReviewScreen)),
        );
        container.read(authControllerProvider.notifier).state =
            AuthSessionState(
          status: AuthStatus.guest,
          account: AuthAccount.guest(),
          appState: weekState,
        );
        await tester.pumpAndSettle();

        expect(find.byType(TextField), findsNothing);
        expect(find.byType(Checkbox), findsNothing);
        expect(find.text('Weekly Focus Minutes (Mon–Sun)'), findsOneWidget);
        await _scrollTo(tester, find.text('Total focus time'));
        expect(find.text('Total focus time'), findsOneWidget);
        expect(find.text('Completed vs abandoned'), findsOneWidget);
        await _scrollTo(tester, find.text('Peak Focus Time-of-Day Breakdown'));
        expect(find.text('Peak Focus Time-of-Day Breakdown'), findsOneWidget);
        expect(find.byType(CustomPaint), findsWidgets);
        expect(tester.takeException(), isNull);

        // 2. Stage 7 Review & Improve on Weekday (Thursday) -> countdown badge, ZERO TextField/Checkbox
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              secureTokenStorageProvider.overrideWithValue(storage),
              aiRepositoryProvider.overrideWithValue(_QaAiRepository(storage)),
              notificationServiceProvider
                  .overrideWithValue(_QaNotificationService()),
            ],
            child: MaterialApp(
              theme: theme,
              home: StageLessonScreen(
                stageIndex: 6,
                nowOverride: DateTime(2026, 12, 24, 12, 0), // Thursday -> 2 days until Saturday
              ),
            ),
          ),
        );
        container = ProviderScope.containerOf(
          tester.element(find.byType(StageLessonScreen)),
        );
        container.read(authControllerProvider.notifier).state =
            AuthSessionState(
          status: AuthStatus.guest,
          account: AuthAccount.guest(),
          appState: weekState,
        );
        await tester.pumpAndSettle();

        expect(find.byType(TextField), findsNothing);
        expect(find.byType(Checkbox), findsNothing);
        expect(find.text('Automated Weekend Review'), findsOneWidget);
        expect(find.text('Next review unlocks in 2 days'), findsOneWidget);
        expect(find.text('1. Weekly Focus Recap'), findsOneWidget);
        await _scrollTo(
          tester,
          find.text('2. Optimal High-Priority Focus Window'),
        );
        expect(
          find.text('2. Optimal High-Priority Focus Window'),
          findsOneWidget,
        );
        await _scrollTo(tester, find.text('3. Actionable Goal Adjustments'));
        expect(find.text('3. Actionable Goal Adjustments'), findsOneWidget);
        expect(find.textContaining('Ship Indie Android App'), findsWidgets);
        expect(tester.takeException(), isNull);

        // 3. Stage 7 Review & Improve on Weekend (Saturday) -> unlocked badge!
        final satReport = FocusCoachingEngine.evaluateWeekendReview(
          weekState,
          now: DateTime(2026, 12, 26, 10, 0), // Saturday
        );
        expect(satReport.isWeekendNow, isTrue);
        expect(satReport.countdownBadgeLabel, 'Weekend Review Unlocked');
        expect(satReport.goalAdjustments.length, greaterThanOrEqualTo(3));
      },
    );
  }

  // =========================================================================
  // 23. Custom Animated SplashScreen Choreography & Auto-Routing
  // =========================================================================
  testWidgets(
    'QA 23: Animated SplashScreen plays box->arrow->FocusPath + By ReverieSoft and auto-routes to Login or Home',
    (tester) async {
      _setPhoneViewport(tester, const Size(360, 800));

      // 1. Unauthenticated launch -> plays SplashScreen (~1.9s) then routes to minimalist Login screen
      final unauthStorage = _QaTokenStorage();
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            secureTokenStorageProvider.overrideWithValue(unauthStorage),
            notificationServiceProvider
                .overrideWithValue(_QaNotificationService()),
          ],
          child: const FocusPathApp(useGoogleFonts: false, showSplash: true),
        ),
      );
      await tester.pump();
      expect(find.byType(SplashScreen), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('splash_green_square')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('splash_arrow_icon')),
        findsOneWidget,
      );
      expect(find.text('FocusPath'), findsOneWidget);
      expect(find.text('By ReverieSoft'), findsOneWidget);

      // Verify bold high-contrast "By ReverieSoft" styling
      final creditText = tester.widget<Text>(find.text('By ReverieSoft'));
      expect(creditText.style?.fontWeight, FontWeight.w700);
      expect(creditText.style?.fontSize, greaterThanOrEqualTo(14));

      // Still on splash during 250ms post-frame settle + animation midway (~1150ms total)
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.byType(SplashScreen), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 900));
      expect(find.byType(SplashScreen), findsOneWidget);

      // Complete remaining animation + parallel init + route fade -> lands on minimalist AuthScreen
      await tester.pump(const Duration(milliseconds: 1100));
      await tester.pumpAndSettle();
      expect(find.byType(SplashScreen), findsNothing);
      expect(find.text('Focus deeply. Grow steadily.'), findsOneWidget);
      expect(find.widgetWithText(ElevatedButton, 'Log In'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // 1b. Verify Future.wait waits for BOTH 250ms+1900ms animation AND slow initialization before routing
      final initCompleter = Completer<void>();
      var readyFired = false;
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          child: MaterialApp(
            theme: FocusPathTheme.light(useGoogleFonts: false),
            home: SplashScreen(
              duration: const Duration(milliseconds: 1900),
              startDelay: const Duration(milliseconds: 250),
              initializerOverride: () => initCompleter.future,
              onReady: () => readyFired = true,
            ),
          ),
        ),
      );
      await tester.pump(); // triggers addPostFrameCallback
      await tester.pump(const Duration(milliseconds: 250)); // delay finishes, starts _controller.forward()
      await tester.pump(const Duration(milliseconds: 2000)); // animation completes
      expect(readyFired, isFalse); // Animation done, still waiting on init!
      initCompleter.complete();
      await tester.pump();
      expect(readyFired, isTrue); // Both finished -> ready immediately!

      // 2. Active Supabase/auth session -> plays SplashScreen then routes directly to MainShellScreen (Home)
      final authStorage = _QaTokenStorage();
      await authStorage.saveAccount(
        const AuthAccount(
          userId: 'user-active-1',
          name: 'Active User',
          email: 'active@focuspath.app',
          username: 'activeuser',
          accessToken: 'valid-token',
          refreshToken: 'valid-refresh',
          isGuest: false,
        ),
      );
      final stateRepo = _QaAppStateRepository(authStorage)
        ..remoteState = FocusPathAppState.empty(
          name: 'Active User',
          email: 'active@focuspath.app',
        );
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            secureTokenStorageProvider.overrideWithValue(authStorage),
            appStateRepositoryProvider.overrideWithValue(stateRepo),
            partnerRepositoryProvider
                .overrideWithValue(_QaPartnerRepository(authStorage)),
            aiRepositoryProvider
                .overrideWithValue(_QaAiRepository(authStorage)),
            notificationServiceProvider
                .overrideWithValue(_QaNotificationService()),
            focusShieldLockServiceProvider.overrideWithValue(_QaLockService()),
            ambientAudioServiceProvider
                .overrideWithValue(_QaAmbientAudioService()),
          ],
          child: const FocusPathApp(useGoogleFonts: false, showSplash: true),
        ),
      );
      await tester.pump();
      expect(find.byType(SplashScreen), findsOneWidget);
      expect(find.text('By ReverieSoft'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump(const Duration(milliseconds: 2000));
      await tester.pumpAndSettle();
      expect(find.byType(SplashScreen), findsNothing);
      expect(find.byType(MainShellScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  // =========================================================================
  // 24. Foreground Chimes, _v3 Channels, Settings Sound Tester & 10m Minimum
  // =========================================================================
  testWidgets(
    'QA 24: Foreground chimes fire on To-Do, Practice & 00:00 Focus Shield (no double-ring), _v3 channels active, Settings sound tester works, and 10m timer minimum untouched',
    (tester) async {
      _setPhoneViewport(tester, const Size(360, 800));

      // 1. Verify _v3 channel IDs & bare raw sound resource names (no .ogg, no @raw/)
      expect(NotificationService.focusChannelId, 'focuspath_focus_timer_v3');
      expect(NotificationService.reminderChannelId, 'focuspath_task_reminders_v3');
      expect(NotificationService.partnerChannelId, 'focuspath_partner_alerts_v3');
      expect(NotificationService.focusCompleteSoundResource, 'focus_complete_chime');
      expect(NotificationService.taskReminderSoundResource, 'task_reminder_bell');
      expect(SoundEffectsService.taskDoneAsset, 'assets/audio/task_done_ding.ogg');
      expect(
        SoundEffectsService.focusCompleteAsset,
        'assets/audio/focus_complete_chime.ogg',
      );

      final storage = _QaTokenStorage();
      final notif = _QaNotificationService();
      final sfx = _QaSoundEffectsService();

      // 2. To-Do completion plays foreground task_done_ding immediately
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            secureTokenStorageProvider.overrideWithValue(storage),
            notificationServiceProvider.overrideWithValue(notif),
            soundEffectsServiceProvider.overrideWithValue(sfx),
          ],
          child: MaterialApp(
            theme: FocusPathTheme.light(useGoogleFonts: false),
            home: const Scaffold(body: TodosScreen()),
          ),
        ),
      );
      var container = ProviderScope.containerOf(
        tester.element(find.byType(TodosScreen)),
      );
      await container.read(authControllerProvider.notifier).continueAsGuest();
      await container.read(authControllerProvider.notifier).createTodo(
            title: 'Chime Task',
          );
      await tester.pumpAndSettle();

      await _scrollTo(
        tester,
        find.bySemanticsLabel('Complete task Chime Task'),
      );
      await tester.tap(find.bySemanticsLabel('Complete task Chime Task'));
      await tester.pumpAndSettle();
      expect(sfx.taskDoneCalls, 1);

      // 3. Practice completion plays foreground task_done_ding immediately
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            secureTokenStorageProvider.overrideWithValue(storage),
            notificationServiceProvider.overrideWithValue(notif),
            soundEffectsServiceProvider.overrideWithValue(sfx),
          ],
          child: MaterialApp(
            theme: FocusPathTheme.light(useGoogleFonts: false),
            home: const Scaffold(body: PracticeScreen()),
          ),
        ),
      );
      container = ProviderScope.containerOf(
        tester.element(find.byType(PracticeScreen)),
      );
      await container.read(authControllerProvider.notifier).continueAsGuest();
      await container.read(authControllerProvider.notifier).createPractice(
            title: 'Chime Practice',
          );
      await tester.pumpAndSettle();

      await _scrollTo(tester, find.text('Chime Practice'));
      final practiceCard = find
          .ancestor(
            of: find.text('Chime Practice'),
            matching: find.byType(Container),
          )
          .first;
      final markBtn = find.descendant(
        of: practiceCard,
        matching: find.text('Mark completed'),
      );
      await _scrollTo(tester, markBtn);
      await tester.tap(markBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(sfx.taskDoneCalls, 2);
      await tester.tap(find.text('Keep going'));
      await tester.pumpAndSettle();

      // 4. Natural 00:00 Focus Shield completion plays foreground focus_complete_chime
      //    AND silences duplicate notification sound (playSound: false)
      var fakeNow = DateTime(2026, 12, 24, 10, 0, 0);
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            secureTokenStorageProvider.overrideWithValue(storage),
            notificationServiceProvider.overrideWithValue(notif),
            focusShieldLockServiceProvider.overrideWithValue(_QaLockService()),
            ambientAudioServiceProvider
                .overrideWithValue(_QaAmbientAudioService()),
            soundEffectsServiceProvider.overrideWithValue(sfx),
          ],
          child: MaterialApp(
            theme: FocusPathTheme.light(useGoogleFonts: false),
            home: FocusShieldScreen(
              taskTitle: 'Natural 00:00 Block',
              durationMinutes: 10,
              nowProvider: () => fakeNow,
            ),
          ),
        ),
      );
      await tester.pump();

      fakeNow = fakeNow.add(const Duration(minutes: 10, seconds: 1));
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();

      expect(sfx.focusCompleteCalls, 1);
      expect(notif.focusChimeCalls, 1);
      expect(notif.lastCompletionChimePlaySound, isFalse);

      // 5. Settings Sound Tester buttons + Sound Effects switch work cleanly
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            secureTokenStorageProvider.overrideWithValue(storage),
            notificationServiceProvider.overrideWithValue(notif),
            soundEffectsServiceProvider.overrideWithValue(sfx),
          ],
          child: MaterialApp(
            theme: FocusPathTheme.light(useGoogleFonts: false),
            home: const SettingsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await _scrollTo(tester, find.text('Test Completion Chime'));
      await tester.tap(find.text('Test Completion Chime'));
      await tester.pumpAndSettle();
      expect(sfx.focusCompleteCalls, 2);

      await _scrollTo(tester, find.text('Test Alarm Notification (5s)'));
      await tester.tap(find.text('Test Alarm Notification (5s)'));
      await tester.pumpAndSettle();
      expect(notif.testAlarmCalls, 1);
      expect(notif.lastTestAlarmSeconds, 5);

      // 6. Confirm DailyPlanScreen Focus Timer 10-minute minimum remains UNTOUCHED
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            secureTokenStorageProvider.overrideWithValue(storage),
            notificationServiceProvider.overrideWithValue(notif),
            ambientAudioServiceProvider
                .overrideWithValue(_QaAmbientAudioService()),
          ],
          child: MaterialApp(
            theme: FocusPathTheme.light(useGoogleFonts: false),
            home: const DailyPlanScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await _scrollTo(tester, find.text('Countdown'));
      await tester.tap(find.text('25 minutes').first);
      await tester.pumpAndSettle();
      expect(find.text('10 minutes'), findsWidgets);
      expect(find.text('1 minute'), findsNothing);
      expect(find.text('5 minutes'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
