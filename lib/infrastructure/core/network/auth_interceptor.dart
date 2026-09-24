import 'package:dio/dio.dart';

import '../../../application/auth/ports/secure_storage_port.dart';
import 'api_endpoints.dart';
import 'api_error_mapper.dart';

/// Interceptor that handles auth token injection and one shared refresh.
class AuthInterceptor extends Interceptor {
  final SecureStoragePort _secureStorage;
  final Future<bool> Function() _onTokenRefresh;
  final void Function() _onSessionExpired;
  final Dio _retryDio;

  Future<bool>? _refreshFuture;

  AuthInterceptor({
    required SecureStoragePort secureStorage,
    required Future<bool> Function() onTokenRefresh,
    required void Function() onSessionExpired,
    HttpClientAdapter? retryAdapter,
  }) : _secureStorage = secureStorage,
       _onTokenRefresh = onTokenRefresh,
       _onSessionExpired = onSessionExpired,
       _retryDio = _createRetryDio(retryAdapter);

  @override
  void onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (_isPublicEndpoint(options.path)) {
      handler.next(options);
      return;
    }

    final token = await _secureStorage.getAccessToken();
    if (token != null) {
      options.headers['Authorization'] = 'Bearer $token';
    }

    handler.next(options);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    if (err.response?.statusCode != 401 ||
        _isPublicEndpoint(err.requestOptions.path)) {
      handler.next(err);
      return;
    }

    final refreshFuture = _refreshFuture ??= _refreshSession();

    try {
      final refreshed = await refreshFuture;
      if (!refreshed) {
        handler.reject(ApiErrorMapper.attachFailure(err));
        return;
      }

      final newToken = await _secureStorage.getAccessToken();
      if (newToken != null) {
        err.requestOptions.headers['Authorization'] = 'Bearer $newToken';
      }

      try {
        final response = await _retryDio.fetch<dynamic>(err.requestOptions);
        handler.resolve(response);
      } catch (retryError) {
        handler.reject(_mappedDioException(retryError, err.requestOptions));
      }
    } finally {
      if (identical(_refreshFuture, refreshFuture)) {
        _refreshFuture = null;
      }
    }
  }

  Future<bool> _refreshSession() async {
    try {
      final refreshed = await _onTokenRefresh();
      if (!refreshed) {
        _onSessionExpired();
      }
      return refreshed;
    } catch (_) {
      _onSessionExpired();
      return false;
    }
  }

  bool _isPublicEndpoint(String path) {
    final publicEndpoints = [
      ApiEndpoints.login,
      ApiEndpoints.register,
      ApiEndpoints.refresh,
      ApiEndpoints.mfaVerify,
      ApiEndpoints.passwordRequestReset,
      ApiEndpoints.passwordReset,
    ];
    return publicEndpoints.any((endpoint) => path.contains(endpoint));
  }

  static Dio _createRetryDio(HttpClientAdapter? retryAdapter) {
    final dio = Dio();
    if (retryAdapter != null) {
      dio.httpClientAdapter = retryAdapter;
    }
    dio.interceptors.add(
      InterceptorsWrapper(
        onError: (error, handler) {
          handler.next(ApiErrorMapper.attachFailure(error));
        },
      ),
    );
    return dio;
  }

  static DioException _mappedDioException(
    Object error,
    RequestOptions requestOptions,
  ) {
    if (error is DioException) {
      return ApiErrorMapper.attachFailure(error);
    }
    return DioException(
      requestOptions: requestOptions,
      error: ApiErrorMapper.toFailure(error),
    );
  }
}
