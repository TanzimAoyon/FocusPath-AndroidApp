import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:focuspath_android_app/app.dart';
import 'package:focuspath_android_app/core/services/secure_token_storage.dart';
import 'package:focuspath_android_app/features/auth/domain/auth_account.dart';
import 'package:focuspath_android_app/features/auth/presentation/auth_controller.dart';
import 'package:focuspath_android_app/features/state/domain/app_state_model.dart';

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

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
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
    expect(emptyState.profile.name, 'New User');
    expect(emptyState.profile.handle, 'newuser');
  });

  testWidgets('Auth screen opens and Continue as guest enters 5-tab shell', (
    tester,
  ) async {
    final tokenStorage = _InMemoryTokenStorage();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          secureTokenStorageProvider.overrideWithValue(tokenStorage),
        ],
        child: const FocusPathApp(useGoogleFonts: false),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Continue as guest'), findsOneWidget);

    await tester.ensureVisible(find.text('Continue as guest'));
    await tester.tap(find.text('Continue as guest'));
    await tester.pumpAndSettle();

    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Goals'), findsOneWidget);
    expect(find.text('To-Do'), findsOneWidget);
    expect(find.text('Practice'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);
    expect(find.text('420 XP'), findsOneWidget);
  });
}
