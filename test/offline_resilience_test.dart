import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:focuspath_android_app/app.dart';
import 'package:focuspath_android_app/core/network/api_client.dart';
import 'package:focuspath_android_app/core/network/api_exception.dart';
import 'package:focuspath_android_app/core/services/ambient_audio_service.dart';
import 'package:focuspath_android_app/core/services/focus_shield_lock_service.dart';
import 'package:focuspath_android_app/core/services/home_widget_sync_service.dart';
import 'package:focuspath_android_app/core/services/local_state_storage.dart';
import 'package:focuspath_android_app/core/services/notification_service.dart';
import 'package:focuspath_android_app/core/services/secure_token_storage.dart';
import 'package:focuspath_android_app/core/theme/focuspath_theme.dart';
import 'package:focuspath_android_app/features/auth/domain/auth_account.dart';
import 'package:focuspath_android_app/features/auth/presentation/auth_controller.dart';
import 'package:focuspath_android_app/features/goals/presentation/widgets/milestone_action_sheet.dart';
import 'package:focuspath_android_app/features/partners/presentation/partner_controller.dart';
import 'package:focuspath_android_app/features/partners/presentation/widgets/partner_invite_sheet.dart';
import 'package:focuspath_android_app/features/settings/presentation/settings_screen.dart';
import 'package:focuspath_android_app/features/shell/presentation/main_shell_screen.dart';
import 'package:focuspath_android_app/features/state/domain/app_state_model.dart';

class _InMemoryStorage extends SecureTokenStorage {
  AuthAccount? _account;
  String? _access;
  String? _refresh;

  @override
  Future<void> saveAccount(AuthAccount account) async {
    _account = account;
    _access = account.accessToken;
    _refresh = account.refreshToken;
  }

  @override
  Future<AuthAccount?> readAccount() async =>
      _account?.copyWith(accessToken: _access, refreshToken: _refresh);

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
    _account = null;
    _access = null;
    _refresh = null;
  }
}

/// Simulates complete Airplane Mode / offline / timeout failures at the Dio transport layer.
class _AirplaneModeHttpAdapter implements HttpClientAdapter {
  _AirplaneModeHttpAdapter({this.mode = 'socket'});

  String mode;
  int requestCount = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requestCount++;
    switch (mode) {
      case 'timeout':
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionTimeout,
          message: 'TimeoutException after 15s: Connection timed out',
        );
      case 'send_timeout':
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.sendTimeout,
          message: 'Send timeout exceeded',
        );
      case 'handshake':
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.unknown,
          error: const HandshakeException('Handshake terminated during TLS'),
          message: 'HandshakeException: Handshake terminated',
        );
      case 'raw_client_body':
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.badResponse,
          response: Response<Map<String, dynamic>>(
            requestOptions: options,
            statusCode: 502,
            data: const {
              'error': 'ClientException: SocketException: Failed host lookup',
            },
          ),
        );
      case 'socket':
      default:
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
          error: const SocketException(
            'Failed host lookup: \'focuspath-black.vercel.app\'',
          ),
          message:
              'SocketException: Failed host lookup: focuspath-black.vercel.app',
        );
    }
  }

  @override
  void close({bool force = false}) {}
}

class _SilentNotificationService extends NotificationService {
  int openBatteryCalls = 0;
  int openAppCalls = 0;

  @override
  Future<void> initialize() async {}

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
  }) async =>
      const NotificationScheduleResult(scheduled: true, usedExactAlarm: true);

  @override
  Future<void> cancelDailyStreakReminder() async {}

  @override
  Future<void> cancelNotification(int id) async {}

  @override
  Future<bool> openBatterySettings() async {
    openBatteryCalls++;
    return true;
  }

  @override
  Future<bool> openAppSettings() async {
    openAppCalls++;
    return true;
  }
}

class _NoopLockService extends FocusShieldLockService {
  const _NoopLockService();
  @override
  Future<void> enableWakelock() async {}
  @override
  Future<void> disableWakelock() async {}
  @override
  Future<bool> startStrictScreenLock() async => false;
  @override
  Future<bool> stopStrictScreenLock() async => false;
  @override
  Future<bool> isInStrictScreenLock() async => false;
}

class _NoopAmbientAudioService extends AmbientAudioService {
  @override
  Future<void> playScene(String sceneId, {double? volume}) async {}
  @override
  Future<void> stop({bool fade = true}) async {}
  @override
  Future<void> dispose() async {}
}

void _expectNoRawTechnicalLeak(String text) {
  const forbidden = [
    'SocketException',
    'ClientException',
    'HandshakeException',
    'DioException',
    'TimeoutException',
    'Failed host lookup',
    'ECONNREFUSED',
    'ENOTFOUND',
  ];
  for (final token in forbidden) {
    expect(
      text.toLowerCase(),
      isNot(contains(token.toLowerCase())),
      reason: 'Raw technical token "$token" leaked in user message: "$text"',
    );
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test(
    'Offline 1: ApiClient translates SocketException, Timeouts, Handshake, and raw proxy bodies into friendly copy',
    () async {
      final storage = _InMemoryStorage();
      final adapter = _AirplaneModeHttpAdapter();
      final dio = Dio(BaseOptions(baseUrl: 'https://focuspath-black.vercel.app/api'))
        ..httpClientAdapter = adapter;
      final client = ApiClient(tokenStorage: storage, dio: dio);

      for (final mode in [
        'socket',
        'timeout',
        'send_timeout',
        'handshake',
        'raw_client_body',
      ]) {
        adapter.mode = mode;
        ApiException? caught;
        try {
          await client.post('/auth/login', data: {'email': 'a@b.com', 'password': 'secret'});
        } on ApiException catch (e) {
          caught = e;
        }
        expect(caught, isNotNull, reason: 'Mode $mode should throw ApiException');
        _expectNoRawTechnicalLeak(caught!.message);
        expect(caught.message.isNotEmpty, isTrue);
      }
    },
  );

  testWidgets(
    'Offline 2: Cached session app launch & Guest Mode survive complete Airplane Mode without stalls',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final storage = _InMemoryStorage();
      const account = AuthAccount(
        userId: 'offline-user-1',
        name: 'Offline Learner',
        email: 'offline@focuspath.app',
        username: 'offlinelearner',
        accessToken: 'tok-offline',
        refreshToken: 'ref-offline',
        isGuest: false,
      );
      await storage.saveAccount(account);

      // Seed cached local account state before going into Airplane Mode
      const localStore = LocalStateStorage();
      await localStore.saveAccountCache(
        account.userId!,
        FocusPathAppState.empty(
          name: account.name,
          email: account.email,
          handle: account.username,
        ).copyWith(
          xp: 240,
          streak: 4,
          activeGoalId: 'cached-g1',
          goals: const [
            GoalSummary(id: 'cached-g1', title: 'Offline Cached Goal'),
          ],
        ),
      );

      final adapter = _AirplaneModeHttpAdapter(mode: 'socket');
      final dio = Dio(BaseOptions(baseUrl: 'https://focuspath-black.vercel.app/api'))
        ..httpClientAdapter = adapter;
      final offlineApi = ApiClient(tokenStorage: storage, dio: dio);

      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            secureTokenStorageProvider.overrideWithValue(storage),
            apiClientProvider.overrideWithValue(offlineApi),
            notificationServiceProvider
                .overrideWithValue(_SilentNotificationService()),
            focusShieldLockServiceProvider
                .overrideWithValue(const _NoopLockService()),
            ambientAudioServiceProvider
                .overrideWithValue(_NoopAmbientAudioService()),
            homeWidgetSyncServiceProvider.overrideWithValue(
              HomeWidgetSyncService(
                saveData: (_, _) async => true,
                updateProvider: (_) async => true,
                getInitialUri: () async => null,
                widgetClickStream: const Stream<Uri?>.empty(),
              ),
            ),
          ],
          child: const FocusPathApp(useGoogleFonts: false, showSplash: true),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump(const Duration(milliseconds: 2000));
      await tester.pumpAndSettle();

      // Splash completed & loaded cached session straight into MainShellScreen
      expect(find.byType(MainShellScreen), findsOneWidget);
      expect(find.text('240 XP'), findsOneWidget);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(MainShellScreen)),
      );
      expect(container.read(authControllerProvider).isSyncingState, isFalse);
      expect(
        container.read(authControllerProvider).appState.activeGoal?.title,
        'Offline Cached Goal',
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Offline 3: Login, Sign Up, Mutations, AI Coaching, Partner Search & Home-Widget Sync handle Airplane Mode gracefully',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final storage = _InMemoryStorage();
      final adapter = _AirplaneModeHttpAdapter(mode: 'socket');
      final dio = Dio(BaseOptions(baseUrl: 'https://focuspath-black.vercel.app/api'))
        ..httpClientAdapter = adapter;
      final offlineApi = ApiClient(tokenStorage: storage, dio: dio);
      final widgetSync = HomeWidgetSyncService(
        saveData: (_, _) async => throw PlatformException(code: 'LAUNCHER_BUSY'),
        updateProvider: (_) async => false,
        getInitialUri: () async => null,
        widgetClickStream: const Stream<Uri?>.empty(),
      );

      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            secureTokenStorageProvider.overrideWithValue(storage),
            apiClientProvider.overrideWithValue(offlineApi),
            notificationServiceProvider
                .overrideWithValue(_SilentNotificationService()),
            focusShieldLockServiceProvider
                .overrideWithValue(const _NoopLockService()),
            ambientAudioServiceProvider
                .overrideWithValue(_NoopAmbientAudioService()),
            homeWidgetSyncServiceProvider.overrideWithValue(widgetSync),
          ],
          child: const FocusPathApp(useGoogleFonts: false, showSplash: false),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Offline Login -> friendly error, zero raw SocketException, isBusy resets to false
      await tester.enterText(find.byType(TextFormField).at(0), 'user@focuspath.app');
      await tester.enterText(find.byType(TextFormField).at(1), 'secret123');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Log In'));
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(FocusPathApp)),
      );
      final loginErr = container.read(authControllerProvider).errorMessage ?? '';
      expect(loginErr.isNotEmpty, isTrue);
      _expectNoRawTechnicalLeak(loginErr);
      expect(container.read(authControllerProvider).isBusy, isFalse);

      // 2. Offline Sign Up (timeout mode) -> friendly timeout error, zero raw error
      adapter.mode = 'timeout';
      await tester.tap(find.widgetWithText(TextButton, 'Sign Up'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).at(0), 'new@focuspath.app');
      await tester.enterText(find.byType(TextFormField).at(1), 'secret123');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Sign Up'));
      await tester.pumpAndSettle();

      final signupErr = container.read(authControllerProvider).errorMessage ?? '';
      expect(signupErr.isNotEmpty, isTrue);
      _expectNoRawTechnicalLeak(signupErr);
      expect(container.read(authControllerProvider).isBusy, isFalse);

      // 3. Offline Mutations across Goals, To-Do, Practice, Daily Plan, Profile, Stage 4/5/7 AI & Home-Widget sync
      final authCtrl = container.read(authControllerProvider.notifier);
      await authCtrl.continueAsGuest();
      await tester.pumpAndSettle();

      adapter.mode = 'socket';
      final createdGoal = await authCtrl.createGoal(
        title: 'Offline Resilience Goal',
        why: 'Keep working in Airplane Mode',
      );
      // Let background AI roadmap call fail gracefully offline
      await tester.pumpAndSettle();
      expect(
        container.read(authControllerProvider).generatingGoalIds.contains(createdGoal.id),
        isFalse,
      );

      final todo = await authCtrl.createTodo(title: 'Offline Task');
      await authCtrl.toggleTodo(todo['id']!.toString(), true);
      final practice = await authCtrl.createPractice(title: 'Offline Drill');
      await authCtrl.togglePractice(practice['id']!.toString(), true);
      await authCtrl.addDailyTask('Offline Priority');
      await authCtrl.updateProfile(bio: 'Offline bio', avatar: '🦉');
      await authCtrl.saveStage4Reflection('Short blocks feel best offline.');
      await authCtrl.saveRefreshActivity('cold water splash');

      // Stage 5 AI Break Rule & Stage 7 Weekend Review fall back cleanly offline
      final breakRule = await authCtrl.generateAndSaveAiBreakRule();
      expect(breakRule.isNotEmpty, isTrue);
      _expectNoRawTechnicalLeak(breakRule);

      final weekend = await authCtrl.refreshWeekendReview(
        now: DateTime(2026, 12, 26, 10, 0),
        forceRefresh: true,
      );
      expect(weekend.goalAdjustments.length, greaterThanOrEqualTo(3));

      // Home-Widget sync survives PlatformException cleanly
      final snapshot = await widgetSync.syncFromAppState(
        container.read(authControllerProvider).appState,
        forceRun: true,
      );
      expect(snapshot.suggestedTitle.isNotEmpty, isTrue);

      // 4. MilestoneActionSheet offline -> stops loading, friendly message, Retry button visible
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            secureTokenStorageProvider.overrideWithValue(storage),
            apiClientProvider.overrideWithValue(offlineApi),
            notificationServiceProvider
                .overrideWithValue(_SilentNotificationService()),
          ],
          child: MaterialApp(
            theme: FocusPathTheme.light(useGoogleFonts: false),
            home: Scaffold(
              body: MilestoneActionSheet(
                goal: createdGoal,
                tier: 'short',
                onNavigateToTab: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Try again'), findsOneWidget);
      expect(find.textContaining('SocketException'), findsNothing);
      expect(find.textContaining('ClientException'), findsNothing);

      // 5. PartnerInviteSheet & PartnerController offline -> friendly error, no stuck spinner
      final authOnlyStorage = _InMemoryStorage();
      await authOnlyStorage.saveAccount(
        const AuthAccount(
          userId: 'u-auth-1',
          name: 'Auth User',
          email: 'a@b.com',
          accessToken: 'tok',
          refreshToken: 'ref',
          isGuest: false,
        ),
      );
      final partnerOfflineDio =
          Dio(BaseOptions(baseUrl: 'https://focuspath-black.vercel.app/api'))
            ..httpClientAdapter = adapter;
      final partnerOfflineApi = ApiClient(
        tokenStorage: authOnlyStorage,
        dio: partnerOfflineDio,
      );
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            secureTokenStorageProvider.overrideWithValue(authOnlyStorage),
            apiClientProvider.overrideWithValue(partnerOfflineApi),
            notificationServiceProvider
                .overrideWithValue(_SilentNotificationService()),
            homeWidgetSyncServiceProvider.overrideWithValue(widgetSync),
          ],
          child: MaterialApp(
            theme: FocusPathTheme.light(useGoogleFonts: false),
            home: Scaffold(
              body: PartnerInviteSheet(goal: createdGoal),
            ),
          ),
        ),
      );
      final partnerContainer = ProviderScope.containerOf(
        tester.element(find.byType(PartnerInviteSheet)),
      );
      partnerContainer.read(authControllerProvider.notifier).state =
          AuthSessionState(
        status: AuthStatus.authenticated,
        account: const AuthAccount(
          userId: 'u-auth-1',
          name: 'Auth User',
          email: 'a@b.com',
          accessToken: 'tok',
          refreshToken: 'ref',
          isGuest: false,
        ),
        appState: FocusPathAppState.empty(),
      );
      await tester.pump();

      await tester.enterText(find.byType(TextField), 'alex');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.textContaining('SocketException'), findsNothing);
      expect(find.textContaining('ClientException'), findsNothing);
      expect(find.text(ApiClient.offlineMessage), findsOneWidget);

      final inviteErr = await tester.runAsync(
        () => partnerContainer.read(partnerControllerProvider.notifier).sendInvite(
              receiverId: 'friend-2',
              goalId: createdGoal.id,
              goalTitle: createdGoal.title,
            ),
      );
      expect(inviteErr, isNotNull);
      _expectNoRawTechnicalLeak(inviteErr!);
      expect(tester.takeException(), isNull);
    },
  );

  for (final isDark in const [false, true]) {
    testWidgets(
      'Offline 4: SettingsScreen renders OEM Battery/Notification tip cleanly and triggers Android settings hooks (${isDark ? "Dark" : "Light"} 360x800)',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final notif = _SilentNotificationService();
        final storage = _InMemoryStorage();

        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              secureTokenStorageProvider.overrideWithValue(storage),
              notificationServiceProvider.overrideWithValue(notif),
            ],
            child: MaterialApp(
              theme: isDark
                  ? FocusPathTheme.dark(useGoogleFonts: false)
                  : FocusPathTheme.light(useGoogleFonts: false),
              home: const SettingsScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final listScroll = find
            .descendant(
              of: find.byType(ListView).first,
              matching: find.byType(Scrollable),
            )
            .first;
        await tester.scrollUntilVisible(
          find.text('Battery settings'),
          250,
          scrollable: listScroll,
        );
        await tester.pumpAndSettle();
        expect(find.text('Notifications not ringing?'), findsOneWidget);
        expect(find.text('Battery settings'), findsOneWidget);
        expect(find.text('App info'), findsOneWidget);

        await tester.tap(find.text('Battery settings'));
        await tester.pumpAndSettle();
        expect(notif.openBatteryCalls, 1);

        await tester.tap(find.text('App info'));
        await tester.pumpAndSettle();
        expect(notif.openAppCalls, 1);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
