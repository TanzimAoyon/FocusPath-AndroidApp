import 'package:dio/dio.dart';

import '../config/app_config.dart';
import '../services/secure_token_storage.dart';
import 'api_exception.dart';

/// Centralized Dio HTTP client targeting FocusPath's production Vercel backend.
///
/// Automatically attaches `Authorization: Bearer <access_token>` to protected
/// requests and refreshes expired sessions via `POST /api/auth/refresh`.
class ApiClient {
  ApiClient({
    required this.tokenStorage,
    Dio? dio,
  }) : _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: AppConfig.apiBaseUrl,
                connectTimeout: const Duration(seconds: 15),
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

  final SecureTokenStorage tokenStorage;
  final Dio _dio;

  static const _retriedKey = 'focuspath_retried_after_refresh';
  static const _publicPaths = {
    AppConfig.authLogin,
    AppConfig.authSignup,
    AppConfig.authRefresh,
  };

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
    try {
      final response = await _dio.get<dynamic>(
        path,
        queryParameters: queryParameters,
      );
      return response.data;
    } on DioException catch (error) {
      throw _mapDioError(error);
    }
  }

  Future<dynamic> post(
    String path, {
    Object? data,
  }) async {
    try {
      final response = await _dio.post<dynamic>(path, data: data);
      return response.data;
    } on DioException catch (error) {
      throw _mapDioError(error);
    }
  }

  Future<dynamic> put(
    String path, {
    Object? data,
  }) async {
    try {
      final response = await _dio.put<dynamic>(path, data: data);
      return response.data;
    } on DioException catch (error) {
      throw _mapDioError(error);
    }
  }

  Future<dynamic> delete(String path) async {
    try {
      final response = await _dio.delete<dynamic>(path);
      return response.data;
    } on DioException catch (error) {
      throw _mapDioError(error);
    }
  }

  ApiException _mapDioError(DioException error) {
    final statusCode = error.response?.statusCode;
    final body = error.response?.data;

    if (body is Map<String, dynamic>) {
      final message = body['error']?.toString() ??
          body['message']?.toString() ??
          'Request failed (${statusCode ?? 'network error'}).';
      return ApiException(
        message,
        statusCode: statusCode,
        details: body['details']?.toString(),
      );
    }

    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.connectionError) {
      return const ApiException(
        'Cannot reach FocusPath server. Check your internet connection and try again.',
      );
    }

    return ApiException(
      error.message ?? 'Unexpected network error.',
      statusCode: statusCode,
    );
  }
}
