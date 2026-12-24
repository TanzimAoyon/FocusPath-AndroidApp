import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:focuspath_android_app/app.dart';
import 'package:focuspath_android_app/core/network/api_client.dart';
import 'package:focuspath_android_app/core/services/ambient_audio_service.dart';
import 'package:focuspath_android_app/core/services/focus_shield_lock_service.dart';
import 'package:focuspath_android_app/core/services/notification_service.dart';
import 'package:focuspath_android_app/core/services/secure_token_storage.dart';
import 'package:focuspath_android_app/core/widgets/focuspath_avatar.dart';
import 'package:focuspath_android_app/features/auth/domain/auth_account.dart';
import 'package:focuspath_android_app/features/auth/presentation/auth_controller.dart';
import 'package:focuspath_android_app/features/daily/presentation/daily_plan_screen.dart';
import 'package:focuspath_android_app/features/focus_shield/presentation/focus_shield_screen.dart';
import 'package:focuspath_android_app/features/goals/data/ai_repository.dart';
import 'package:focuspath_android_app/features/goals/presentation/goals_screen.dart';
import 'package:focuspath_android_app/features/practice/presentation/practice_screen.dart';
import 'package:focuspath_android_app/features/profile/presentation/profile_screen.dart';
import 'package:focuspath_android_app/features/roadmap/domain/roadmap_stage.dart';
import 'package:focuspath_android_app/features/state/domain/app_state_model.dart';
import 'package:focuspath_android_app/features/todos/presentation/todos_screen.dart';

class _InMemoryTokenStorage extends SecureTokenStorage {
  AuthAccount? _account;
  String? _accessToken;
  String? _refreshToken;

  @override
  Future<void> saveAccount(AuthAccount account) async {
    _account = account;
    _accessToken = account.accessToken;
    _refreshToken = account.refreshToken;
  }

  @override
  Future<AuthAccount?> readAccount() async {
    if (_account == null) return null;
    return _account!.copyWith(
      accessToken: _accessToken,
      refreshToken: _refreshToken,
    );
  }

  @override
  Future<String?> readAccessToken() async => _accessToken;

  @override
  Future<String?> readRefreshToken() async => _refreshToken;

  @override
  Future<void> updateTokens({
    required String accessToken,
    String? refreshToken,
  }) async {
    _accessToken = accessToken;
    if (refreshToken != null) _refreshToken = refreshToken;
  }

  @override
  Future<void> clear() async {
    _account = null;
    _accessToken = null;
    _refreshToken = null;
  }
}

class _FakeAmbientAudioService extends AmbientAudioService {
  final List<String> playedScenes = [];
  double lastVolume = 0.65;
  int pauseCalls = 0;
  int resumeCalls = 0;
  int stopCalls = 0;
  String _scene = AmbientSoundCatalog.silenceId;

  @override
  String get currentSceneId => _scene;

  @override
  double get volume => lastVolume;

  @override
  Future<void> playScene(String sceneId, {double? volume}) async {
    _scene = AmbientSoundCatalog.normalizeId(sceneId);
    if (volume != null) lastVolume = volume.clamp(0.0, 1.0);
    if (_scene == AmbientSoundCatalog.silenceId) {
      stopCalls++;
    } else {
      playedScenes.add(_scene);
    }
  }

  @override
  Future<void> setVolume(double volume) async {
    lastVolume = volume.clamp(0.0, 1.0);
  }

  @override
  Future<void> pause({bool fade = true}) async {
    pauseCalls++;
  }

  @override
  Future<void> resume({bool fade = true}) async {
    resumeCalls++;
  }

  @override
  Future<void> stop({bool fade = true}) async {
    stopCalls++;
  }

  @override
  Future<void> dispose() async {}
}

class _FakeAiRepository extends AiRepository {
  _FakeAiRepository()
      : super(apiClient: ApiClient(tokenStorage: _InMemoryTokenStorage()));

  @override
  Future<GoalRoadmapData> generateRoadmap({
    required String title,
    String why = '',
  }) async {
    return GoalRoadmapData(
      quote: 'Steady practice builds real fluency in $title.',
      shortMilestones: [
        RoadmapMilestoneItem(
          title: 'First milestone',
          description: 'Complete 3 focused starter drills for $title.',
        ),
      ],
      midMilestone: RoadmapMilestoneItem(
        title: 'Mid milestone',
        description: 'Ship one independent project applying $title.',
      ),
      longMilestone: RoadmapMilestoneItem(
        title: 'Long milestone',
        description: 'Demonstrate confident mastery of $title.',
      ),
      tasks: ['Complete first starter drill for $title'],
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
    return const MilestoneSuggestionSet(
      tasks: [
        MilestoneActionSuggestion(
          title: 'Draft core checklist',
          description: 'Write the 3 concrete steps for this milestone.',
          priority: 'high',
          duration: 25,
        ),
      ],
      practices: [
        MilestoneActionSuggestion(
          title: '25-minute guided drill',
          description: 'Practise one core skill without looking up solutions.',
          priority: 'medium',
          duration: 25,
        ),
      ],
    );
  }
}

class _FakeLockService extends FocusShieldLockService {
  _FakeLockService();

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

class _FakeNotificationService extends NotificationService {
  int focusScheduleCalls = 0;
  int focusCancelCalls = 0;
  int focusChimeCalls = 0;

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

  @override
  Future<void> showFocusCompletionChime({
    required String taskTitle,
    bool playSound = true,
  }) async {
    focusChimeCalls++;
  }

  @override
  Future<void> cancelFocusTimerNotification() async {
    focusCancelCalls++;
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('com.focuspath/device_info'),
      (call) async {
        if (call.method == 'getLocalTimezone') return 'Asia/Dhaka';
        return null;
      },
    );
  });

  test('Clean empty state for new authenticated accounts has zero demo items', () {
    final emptyState = FocusPathAppState.empty(
      name: 'New User',
      email: 'new@example.com',
      handle: 'newuser',
    );

    expect(emptyState.xp, 0);
    expect(emptyState.streak, 0);
    expect(emptyState.goals, isEmpty);
    expect(emptyState.todos, isEmpty);
    expect(emptyState.practices, isEmpty);
    expect(emptyState.daily.tasks, isEmpty);
    expect(emptyState.profile.name, 'New User');
    expect(emptyState.profile.handle, 'newuser');
  });

  test('Sequential milestone and 7-stage roadmap unlock rules match web spec', () {
    const starterGoal = GoalSummary(
      id: 'g1',
      title: 'Learn Dart',
      shortProgress: 60,
      midProgress: 0,
      longProgress: 0,
    );
    expect(starterGoal.isMidUnlocked, isFalse);
    expect(starterGoal.isLongUnlocked, isFalse);
    expect(RoadmapStage.isUnlocked(0, starterGoal), isTrue);
    expect(RoadmapStage.isUnlocked(1, starterGoal), isTrue);
    expect(RoadmapStage.isUnlocked(2, starterGoal), isFalse);

    const midProgressGoal = GoalSummary(
      id: 'g2',
      title: 'Learn Flutter',
      shortProgress: 100,
      midProgress: 45,
      longProgress: 10,
    );
    expect(midProgressGoal.isMidUnlocked, isTrue);
    expect(midProgressGoal.isLongUnlocked, isTrue);
    expect(RoadmapStage.isUnlocked(2, midProgressGoal), isTrue);
    expect(RoadmapStage.isUnlocked(3, midProgressGoal), isTrue);
    expect(RoadmapStage.isUnlocked(4, midProgressGoal), isFalse);
  });

  testWidgets(
    'Full web parity: Drawer nav, Personal To-Do CRUD + working checkbox XP, Practice checkbox, Daily Plan, and no Mentor Mode',
    (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final tokenStorage = _InMemoryTokenStorage();
      final fakeAi = _FakeAiRepository();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            secureTokenStorageProvider.overrideWithValue(tokenStorage),
            aiRepositoryProvider.overrideWithValue(fakeAi),
          ],
          child: const FocusPathApp(useGoogleFonts: false, showSplash: false),
        ),
      );

      await tester.pumpAndSettle();

      // Enter Guest Mode
      final container = ProviderScope.containerOf(
        tester.element(find.byType(FocusPathApp)),
      );
      await container.read(authControllerProvider.notifier).continueAsGuest();
      await tester.pumpAndSettle();

      expect(find.text('420 XP'), findsOneWidget);
      expect(find.text('Plan today'), findsOneWidget);

      // Verify full navigation drawer contains Roadmap, Daily Plan & Weekly Review
      await tester.tap(find.byTooltip('Open navigation menu'));
      await tester.pumpAndSettle();
      expect(find.text('Roadmap'), findsOneWidget);
      expect(find.text('Daily Plan & Focus Shield'), findsOneWidget);
      expect(find.text('Weekly Review'), findsOneWidget);
      expect(find.textContaining('Mentor'), findsNothing);

      // Open Daily Plan from Drawer and test interactive Top-3 checkbox
      await tester.tap(find.text('Daily Plan & Focus Shield'));
      await tester.pumpAndSettle();
      expect(find.byType(DailyPlanScreen), findsOneWidget);
      expect(find.text('1/3 complete'), findsOneWidget);
      await tester.tap(find.text('Practice Dart async patterns'));
      await tester.pumpAndSettle();
      expect(find.text('2/3 complete'), findsOneWidget);

      // Return to main shell
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Test To-Do tab: manual creation + working checkbox (+15 XP)
      await tester.tap(find.text('To-Do'));
      await tester.pumpAndSettle();
      expect(find.byType(TodosScreen), findsOneWidget);

      final todoScrollable = find.descendant(
        of: find.byType(TodosScreen),
        matching: find.byType(Scrollable),
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Task'),
        'Write FocusPath unit tests',
      );
      await tester.drag(todoScrollable.first, const Offset(0, -450));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save task'));
      await tester.pumpAndSettle();

      await tester.drag(todoScrollable.first, const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(find.text('Write FocusPath unit tests'), findsOneWidget);

      // Toggle checkbox on newly created personal To-Do -> awards +15 XP (420 -> 435)
      // and advances demo-goal-1 midProgress 45% -> 50%, unlocking Stage 4!
      await tester.tap(
        find.bySemanticsLabel('Complete task Write FocusPath unit tests'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Stage unlocked'), findsOneWidget);
      await tester.tap(find.text('OK, let’s go'));
      await tester.pumpAndSettle();
      expect(find.text('435 XP'), findsOneWidget);

      // Test Practice tab: mark practice complete (+10 XP -> 445 XP)
      await tester.tap(find.text('Practice'));
      await tester.pumpAndSettle();
      expect(find.byType(PracticeScreen), findsOneWidget);

      final practiceScrollable = find.descendant(
        of: find.byType(PracticeScreen),
        matching: find.byType(Scrollable),
      );
      await tester.drag(practiceScrollable.first, const Offset(0, -700));
      await tester.pumpAndSettle();
      await tester.drag(practiceScrollable.first, const Offset(0, -300));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mark completed').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('Keep going'), findsOneWidget);
      await tester.tap(find.text('Keep going'));
      await tester.pumpAndSettle();
      expect(find.text('445 XP'), findsOneWidget);

      // Verify Goals AI roadmap creation still works
      await tester.tap(find.text('Goals'));
      await tester.pumpAndSettle();
      final goalsScrollable = find.descendant(
        of: find.byType(GoalsScreen),
        matching: find.byType(Scrollable),
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Goal name'),
        'Master Kotlin Coroutines',
      );
      await tester.drag(goalsScrollable.first, const Offset(0, -240));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Create goal'));
      await tester.pumpAndSettle();
      await tester.drag(goalsScrollable.first, const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(find.text('Master Kotlin Coroutines'), findsOneWidget);

      // Verify Profile avatar picker (web animals, wizards/characters, & Focus Badges) and zero Mentor Mode UI
      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();
      expect(find.text('Progress you can actually see.'), findsOneWidget);
      expect(find.textContaining('Mentor'), findsNothing);

      // Open Profile editor, switch to Wizards & Characters, select Wizard, and save
      await tester.tap(find.text('Edit profile'));
      await tester.pumpAndSettle();
      final profileScrollable = find.descendant(
        of: find.byType(ProfileScreen),
        matching: find.byType(Scrollable),
      );
      await tester.drag(profileScrollable.first, const Offset(0, -320));
      await tester.pumpAndSettle();

      expect(find.text('Animals & Nature'), findsOneWidget);
      expect(find.text('Wizards & Characters'), findsOneWidget);
      expect(find.text('Focus Badges'), findsOneWidget);

      await tester.tap(find.text('Wizards & Characters'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Wizard'));
      await tester.pumpAndSettle();
      await tester.drag(profileScrollable.first, const Offset(0, -180));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save profile'));
      await tester.pumpAndSettle();
      await tester.drag(profileScrollable.first, const Offset(0, 420));
      await tester.pumpAndSettle();
      expect(find.text('🧙'), findsOneWidget);
    },
  );

  test(
    'FocusPathAvatar preserves all 14 web avatars, wizards/characters, and 10 vector Focus Badges with Supabase parity',
    () {
      const exactWebAvatars = [
        '🦊', '🐼', '🦉', '🐯', '🌱', '🐻', '🐸',
        '🐰', '🐱', '🐶', '🦋', '⭐', '🌻', '🐧',
      ];
      for (final avatar in exactWebAvatars) {
        expect(FocusPathAvatar.resolveChoice(avatar), isNotNull);
        expect(FocusPathAvatar.normalizeForStorage(avatar), avatar);
        expect(FocusPathAvatar.resolveVectorIcon(avatar), isNull);
      }

      // Wizards & fictional characters save exact Unicode value for web/Supabase parity
      for (final character in const ['🧙', '🧝', '🧚', '🦄', '🐉', '🤖']) {
        expect(FocusPathAvatar.resolveChoice(character), isNotNull);
        expect(FocusPathAvatar.normalizeForStorage(character), character);
      }

      // All 10 Flutter Focus Badges are retained and normalize legacy keys to web-safe symbols
      expect(
        FocusPathAvatar.choicesForCategory(AvatarCategory.badges).length,
        10,
      );
      expect(FocusPathAvatar.normalizeForStorage('compass'), '🧭');
      expect(FocusPathAvatar.resolveVectorIcon('🧭'), Icons.explore_rounded);
      expect(FocusPathAvatar.resolveVectorIcon('compass'), Icons.explore_rounded);
    },
  );

  testWidgets(
    'Phase 3: NotificationService resolves Android local timezone and FocusShield handles manual unpin cleanly',
    (tester) async {
      final tokenStorage = _InMemoryTokenStorage();
      final fakeLock = _FakeLockService();
      final fakeNotif = _FakeNotificationService();
      final fakeAudio = _FakeAmbientAudioService();

      final realNotif = NotificationService();
      await tester.runAsync(() => realNotif.initialize());
      expect(realNotif.resolvedTimezoneName, 'Asia/Dhaka');

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            secureTokenStorageProvider.overrideWithValue(tokenStorage),
            focusShieldLockServiceProvider.overrideWithValue(fakeLock),
            notificationServiceProvider.overrideWithValue(fakeNotif),
            ambientAudioServiceProvider.overrideWithValue(fakeAudio),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const FocusShieldScreen(
                            taskTitle: 'Deep Focus Block',
                            durationMinutes: 25,
                            strictLockEnabled: true,
                          ),
                        ),
                      );
                    },
                    child: const Text('Launch Shield'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Launch Shield'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      // Allow 2s pin confirmation check
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      expect(fakeLock.startCalls, 1);
      expect(fakeNotif.focusScheduleCalls, 1);
      expect(find.text('STRICT LOCK ACTIVE'), findsOneWidget);
      expect(find.text('Hold 3s to emergency unlock'), findsOneWidget);
      expect(find.text('Exact completion alarm active'), findsOneWidget);

      // Complete now button must NEVER exist
      expect(find.text('Complete now'), findsNothing);

      // Simulate user manually unpinning via Android system gesture
      fakeLock.pinned = false;
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();

      expect(
        find.text(
          'Screen pinning was exited early. Your timer is still running.',
        ),
        findsOneWidget,
      );
      expect(find.text('Re-pin'), findsOneWidget);

      // Abandon session via confirmation dialog -> stops lock/audio, cancels alarm, pops with zero XP
      await tester.ensureVisible(find.text('End early / Abandon session'));
      await tester.tap(find.text('End early / Abandon session'));
      await tester.pumpAndSettle();
      expect(find.text('Abandon focus session?'), findsOneWidget);

      await tester.tap(find.text('Abandon session'));
      await tester.pumpAndSettle();

      expect(fakeLock.stopCalls, greaterThanOrEqualTo(1));
      expect(fakeNotif.focusCancelCalls, greaterThanOrEqualTo(1));
      expect(fakeAudio.stopCalls, greaterThanOrEqualTo(1));
      expect(fakeNotif.focusChimeCalls, 0);
      expect(find.text('Launch Shield'), findsOneWidget);
    },
  );

  testWidgets(
    'Ambient audio scenes (5 scenes + Off + volume) and custom _v3 notification chimes are wired',
    (tester) async {
      // Verify all 5 scenes + Off exist in catalog with bundled .ogg paths
      expect(AmbientSoundCatalog.scenes.length, 6);
      expect(
        AmbientSoundCatalog.scenes.map((s) => s.id).toList(),
        ['silence', 'rain', 'classroom', 'library', 'forest', 'morning'],
      );
      for (final scene in AmbientSoundCatalog.scenes.skip(1)) {
        expect(scene.assetPath, 'assets/audio/${scene.id}.ogg');
      }

      // Verify bumped _v3 notification channels & bare custom raw resource chime names
      expect(NotificationService.focusChannelId, endsWith('_v3'));
      expect(NotificationService.reminderChannelId, endsWith('_v3'));
      expect(NotificationService.partnerChannelId, endsWith('_v3'));
      expect(
        NotificationService.focusCompleteSoundResource,
        'focus_complete_chime',
      );
      expect(
        NotificationService.taskReminderSoundResource,
        'task_reminder_bell',
      );

      final tokenStorage = _InMemoryTokenStorage();
      final fakeLock = _FakeLockService();
      final fakeNotif = _FakeNotificationService();
      final fakeAudio = _FakeAmbientAudioService();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            secureTokenStorageProvider.overrideWithValue(tokenStorage),
            focusShieldLockServiceProvider.overrideWithValue(fakeLock),
            notificationServiceProvider.overrideWithValue(fakeNotif),
            ambientAudioServiceProvider.overrideWithValue(fakeAudio),
          ],
          child: const MaterialApp(
            home: FocusShieldScreen(
              taskTitle: 'Ambient Study Block',
              durationMinutes: 25,
            ),
          ),
        ),
      );
      await tester.pump();

      // All 5 scenes + Off are visible in Focus Shield ambient controls
      expect(find.text('Off'), findsWidgets);
      expect(find.text('Rain'), findsOneWidget);
      expect(find.text('Real Classroom'), findsOneWidget);
      expect(find.text('Library'), findsOneWidget);
      expect(find.text('Forest'), findsOneWidget);
      expect(find.text('Morning'), findsOneWidget);

      // Select Library -> triggers AmbientAudioService.playScene('library') & shows volume slider
      await tester.ensureVisible(find.text('Library'));
      await tester.tap(find.text('Library'));
      await tester.pump();
      expect(fakeAudio.playedScenes, contains('library'));
      expect(find.byType(Slider), findsOneWidget);

      // Switch to Morning -> plays morning scene
      await tester.ensureVisible(find.text('Morning'));
      await tester.tap(find.text('Morning'));
      await tester.pump();
      expect(fakeAudio.playedScenes, contains('morning'));

      // Pause session -> pauses ambient audio; Resume -> resumes ambient audio
      await tester.ensureVisible(find.text('Pause session'));
      await tester.tap(find.text('Pause session'));
      await tester.pump();
      expect(fakeAudio.pauseCalls, 1);

      await tester.tap(find.text('Resume session'));
      await tester.pump();
      expect(fakeAudio.resumeCalls, 1);
    },
  );
}
