import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';

import '../config/app_config.dart';
import '../services/secure_token_storage.dart';
import 'api_exception.dart';

/// Centralized Dio HTTP client targeting FocusPath's production Vercel backend.
///
/// Automatically attaches `Authorization: Bearer <access_token>` to protected
/// requests, refreshes expired sessions via `POST /api/auth/refresh`, and
/// translates all network/offline/timeout failures into user-friendly copy.
class ApiClient {
  ApiClient({
    required this.tokenStorage,
    Dio? dio,
  }) : _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: AppConfig.apiBaseUrl,
                connectTimeout: const Duration(seconds: 15),
                sendTimeout: const Duration(seconds: 15),
                receiveTimeout: const Duration(seconds: 30),
                headers: const {
                  'Content-Type': 'application/json',
                  'Accept': 'application/json',
                },
              ),
            ) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: _onRequest,
        onError: _onError,
      ),
    );
  }

  static const String offlineMessage =
      'You appear to be offline. Check your internet connection and try again.';
  static const String timeoutMessage =
      'FocusPath took too long to respond. Check your connection and try again.';
  static const String serverFallbackMessage =
      'Could not reach FocusPath right now. Please try again in a moment.';

  final SecureTokenStorage tokenStorage;
  final Dio _dio;

  static const _retriedKey = 'focuspath_retried_after_refresh';
  static const _publicPaths = {
    AppConfig.authLogin,
    AppConfig.authSignup,
    AppConfig.authRefresh,
  };

  static final RegExp _rawTechnicalPattern = RegExp(
    r'SocketException|ClientException|HandshakeException|DioException|HttpException|TimeoutException|TlsException|OSError|Failed host lookup|Network is unreachable|Connection refused|Connection reset|Connection closed|Software caused connection abort|ECONNREFUSED|ENOTFOUND|ETIMEDOUT|XMLHttpRequest',
    caseSensitive: false,
  );

  /// Sanitizes any error string so raw platform/socket technical exceptions never
  /// leak to user-facing SnackBars, banners, or dialogs.
  static String sanitizeMessage(String? raw, {int? statusCode}) {
    final trimmed = (raw ?? '').trim();
    if (trimmed.isEmpty) {
      return statusCode != null && statusCode >= 500
          ? serverFallbackMessage
          : offlineMessage;
    }
    if (_rawTechnicalPattern.hasMatch(trimmed)) {
      if (trimmed.toLowerCase().contains('timeout') ||
          trimmed.toLowerCase().contains('etimedout')) {
        return timeoutMessage;
      }
      return offlineMessage;
    }
    return trimmed;
  }

  Future<void> _onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final isPublic = _publicPaths.contains(options.path);
    if (!isPublic) {
      final token = await tokenStorage.readAccessToken();
      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $token';
      }
    }
    handler.next(options);
  }

  Future<void> _onError(
    DioException error,
    ErrorInterceptorHandler handler,
  ) async {
    final statusCode = error.response?.statusCode;
    final options = error.requestOptions;
    final alreadyRetried = options.extra[_retriedKey] == true;
    final isPublic = _publicPaths.contains(options.path);

    if (statusCode == 401 && !alreadyRetried && !isPublic) {
      final refreshed = await _tryRefreshSession();
      if (refreshed != null) {
        options.headers['Authorization'] = 'Bearer $refreshed';
        options.extra[_retriedKey] = true;
        try {
          final response = await _dio.fetch<dynamic>(options);
          return handler.resolve(response);
        } on DioException catch (retryError) {
          return handler.next(retryError);
        }
      }
    }

    handler.next(error);
  }

  Future<String?> _tryRefreshSession() async {
    final refreshToken = await tokenStorage.readRefreshToken();
    if (refreshToken == null || refreshToken.isEmpty) return null;

    try {
      final refreshDio = Dio(
        BaseOptions(
          baseUrl: AppConfig.apiBaseUrl,
          connectTimeout: const Duration(seconds: 15),
          sendTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 15),
          headers: const {'Content-Type': 'application/json'},
        ),
      );

      final response = await refreshDio.post<Map<String, dynamic>>(
        AppConfig.authRefresh,
        data: {'refreshToken': refreshToken},
      );

      final session = response.data?['session'];
      if (session is Map<String, dynamic>) {
        final newAccess = session['access_token'] as String?;
        final newRefresh = session['refresh_token'] as String?;
        if (newAccess != null && newAccess.isNotEmpty) {
          await tokenStorage.updateTokens(
            accessToken: newAccess,
            refreshToken: newRefresh ?? refreshToken,
          );
          return newAccess;
        }
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  Future<dynamic> get(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    return _guardRequest(
      () => _dio.get<dynamic>(path, queryParameters: queryParameters),
    );
  }

  Future<dynamic> post(
    String path, {
    Object? data,
  }) async {
    return _guardRequest(() => _dio.post<dynamic>(path, data: data));
  }

  Future<dynamic> put(
    String path, {
    Object? data,
  }) async {
    return _guardRequest(() => _dio.put<dynamic>(path, data: data));
  }

  Future<dynamic> delete(String path) async {
    return _guardRequest(() => _dio.delete<dynamic>(path));
  }

  Future<dynamic> _guardRequest(
    Future<Response<dynamic>> Function() run,
  ) async {
    try {
      final response = await run();
      return response.data;
    } on DioException catch (error) {
      throw _mapDioError(error);
    } on SocketException {
      throw const ApiException(offlineMessage);
    } on TimeoutException {
      throw const ApiException(timeoutMessage);
    } on FormatException {
      throw const ApiException(serverFallbackMessage);
    }
  }

  ApiException _mapDioError(DioException error) {
    final statusCode = error.response?.statusCode;
    final body = error.response?.data;

    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.sendTimeout ||
        error.type == DioExceptionType.receiveTimeout) {
      return ApiException(timeoutMessage, statusCode: statusCode);
    }

    if (error.type == DioExceptionType.connectionError ||
        error.type == DioExceptionType.badCertificate ||
        error.error is SocketException ||
        error.error is HandshakeException ||
        error.error is HttpException) {
      return ApiException(offlineMessage, statusCode: statusCode);
    }

    if (error.error is TimeoutException) {
      return ApiException(timeoutMessage, statusCode: statusCode);
    }

    if (error.type == DioExceptionType.cancel) {
      return const ApiException('Request was cancelled. Please try again.');
    }

    if (body is Map<String, dynamic>) {
      final rawMsg = body['error']?.toString() ?? body['message']?.toString();
      final rawDetails = body['details']?.toString();
      final sanitizedDetails = (rawDetails != null &&
              rawDetails.trim().isNotEmpty &&
              !_rawTechnicalPattern.hasMatch(rawDetails))
          ? rawDetails.trim()
          : null;
      return ApiException(
        sanitizeMessage(rawMsg, statusCode: statusCode),
        statusCode: statusCode,
        details: sanitizedDetails,
      );
    }

    return ApiException(
      sanitizeMessage(error.message, statusCode: statusCode),
      statusCode: statusCode,
    );
  }
}
