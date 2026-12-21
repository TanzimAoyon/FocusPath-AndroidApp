import '../../../core/config/app_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../domain/auth_account.dart';

class SignUpOutcome {
  const SignUpOutcome({
    this.account,
    this.requiresEmailConfirmation = false,
  });

  final AuthAccount? account;
  final bool requiresEmailConfirmation;
}

/// Handles Supabase Auth via FocusPath's existing Vercel Express API:
/// - `POST /api/auth/login`
/// - `POST /api/auth/signup`
/// - `POST /api/auth/logout`
class AuthRepository {
  const AuthRepository({required this.apiClient});

  final ApiClient apiClient;

  Future<AuthAccount> login({
    required String email,
    required String password,
  }) async {
    final response = await apiClient.post(
      AppConfig.authLogin,
      data: {
        'email': email.trim(),
        'password': password,
      },
    );

    if (response is! Map<String, dynamic>) {
      throw const ApiException('Invalid response from sign-in service.');
    }

    final session = response['session'];
    final user = response['user'];
    if (session is! Map<String, dynamic> ||
        session['access_token'] == null ||
        session['access_token'].toString().isEmpty) {
      throw const ApiException('Sign in did not return an active session.');
    }

    final userMap = user is Map<String, dynamic> ? user : const <String, dynamic>{};
    final metadata = userMap['user_metadata'];
    final metadataName = metadata is Map<String, dynamic>
        ? metadata['name']?.toString()
        : null;
    final resolvedEmail = (userMap['email'] ?? email).toString().trim();
    final fallbackName = resolvedEmail.contains('@')
        ? resolvedEmail.split('@').first
        : 'FocusPath Learner';

    return AuthAccount(
      userId: userMap['id']?.toString(),
      name: (metadataName != null && metadataName.trim().isNotEmpty)
          ? metadataName.trim()
          : fallbackName,
      email: resolvedEmail,
      isGuest: false,
      accessToken: session['access_token'].toString(),
      refreshToken: session['refresh_token']?.toString(),
    );
  }

  Future<SignUpOutcome> signUp({
    required String name,
    required String email,
    required String password,
    String username = '',
  }) async {
    final trimmedName = name.trim();
    final trimmedEmail = email.trim();
    final trimmedUsername = username.trim().replaceFirst(RegExp(r'^@+'), '');

    final response = await apiClient.post(
      AppConfig.authSignup,
      data: {
        'name': trimmedName,
        'email': trimmedEmail,
        'password': password,
        if (trimmedUsername.isNotEmpty) 'username': trimmedUsername,
      },
    );

    if (response is! Map<String, dynamic>) {
      throw const ApiException('Invalid response from sign-up service.');
    }

    final session = response['session'];
    final user = response['user'];
    if (session is! Map<String, dynamic> ||
        session['access_token'] == null ||
        session['access_token'].toString().isEmpty) {
      return const SignUpOutcome(requiresEmailConfirmation: true);
    }

    final userMap = user is Map<String, dynamic> ? user : const <String, dynamic>{};
    return SignUpOutcome(
      account: AuthAccount(
        userId: userMap['id']?.toString(),
        name: trimmedName,
        email: (userMap['email'] ?? trimmedEmail).toString().trim(),
        username: trimmedUsername,
        isGuest: false,
        accessToken: session['access_token'].toString(),
        refreshToken: session['refresh_token']?.toString(),
      ),
    );
  }

  Future<void> logout() async {
    await apiClient.post(AppConfig.authLogout);
  }
}
