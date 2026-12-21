import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/services/focus_shield_lock_service.dart';
import '../../../core/services/local_state_storage.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/services/secure_token_storage.dart';
import '../../state/data/app_state_repository.dart';
import '../../state/domain/app_state_model.dart';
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

final authControllerProvider =
    NotifierProvider<AuthController, AuthSessionState>(AuthController.new);

class AuthController extends Notifier<AuthSessionState> {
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
        errorMessage: 'Could not create your account right now. Please try again.',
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
