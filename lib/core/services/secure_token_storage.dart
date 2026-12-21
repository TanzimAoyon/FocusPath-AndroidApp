import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../features/auth/domain/auth_account.dart';

/// Persists Supabase JWT tokens (`access_token`, `refresh_token`) and active
/// account session metadata securely via Android Keystore (`flutter_secure_storage`).
class SecureTokenStorage {
  SecureTokenStorage({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(),
            );

  final FlutterSecureStorage _storage;

  static const _accountKey = 'focuspath_active_account_v1';
  static const _accessTokenKey = 'focuspath_access_token_v1';
  static const _refreshTokenKey = 'focuspath_refresh_token_v1';

  Future<void> saveAccount(AuthAccount account) async {
    await _storage.write(
      key: _accountKey,
      value: jsonEncode(account.toStorageJson()),
    );
    if (account.accessToken != null && account.accessToken!.isNotEmpty) {
      await _storage.write(key: _accessTokenKey, value: account.accessToken);
    } else {
      await _storage.delete(key: _accessTokenKey);
    }
    if (account.refreshToken != null && account.refreshToken!.isNotEmpty) {
      await _storage.write(key: _refreshTokenKey, value: account.refreshToken);
    } else {
      await _storage.delete(key: _refreshTokenKey);
    }
  }

  Future<AuthAccount?> readAccount() async {
    final raw = await _storage.read(key: _accountKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final accessToken = await _storage.read(key: _accessTokenKey);
      final refreshToken = await _storage.read(key: _refreshTokenKey);
      return AuthAccount.fromStorageJson(
        decoded,
        accessToken: accessToken,
        refreshToken: refreshToken,
      );
    } catch (_) {
      return null;
    }
  }

  Future<String?> readAccessToken() => _storage.read(key: _accessTokenKey);

  Future<String?> readRefreshToken() => _storage.read(key: _refreshTokenKey);

  Future<void> updateTokens({
    required String accessToken,
    String? refreshToken,
  }) async {
    await _storage.write(key: _accessTokenKey, value: accessToken);
    if (refreshToken != null && refreshToken.isNotEmpty) {
      await _storage.write(key: _refreshTokenKey, value: refreshToken);
    }
  }

  Future<void> clear() async {
    await Future.wait([
      _storage.delete(key: _accountKey),
      _storage.delete(key: _accessTokenKey),
      _storage.delete(key: _refreshTokenKey),
    ]);
  }
}
