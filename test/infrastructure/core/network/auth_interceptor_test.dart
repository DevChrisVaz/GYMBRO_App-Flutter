import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymbro/application/auth/ports/secure_storage_port.dart';
import 'package:gymbro/domain/auth/auth.dart';
import 'package:gymbro/infrastructure/core/network/api_error_mapper.dart';
import 'package:gymbro/infrastructure/core/network/api_failure.dart';
import 'package:gymbro/infrastructure/core/network/auth_interceptor.dart';

void main() {
  test(
    'one refresh settles concurrent leading and queued replay failures',
    () async {
      final storage = _Storage(accessToken: 'expired-token');
      final refreshGate = Completer<void>();
      var refreshAttempts = 0;
      final initialAdapter = _Adapter(
        (options) => _jsonResponse(
          _canonicalFailure(
            code: 'TOKEN_EXPIRED',
            path: options.path,
            statusCode: 401,
          ),
          401,
        ),
      );
      final retryAdapter = _Adapter((options) {
        final isLeading = options.path == '/protected/leading';
        return _jsonResponse(
          _canonicalFailure(
            code: isLeading ? 'LEADING_REPLAY_FAILED' : 'QUEUED_REPLAY_FAILED',
            path: options.path,
            statusCode: isLeading ? 409 : 422,
            details: {
              'errors': [
                {
                  'field': 'request',
                  'message': 'Replay rejected',
                  'value': 'never-retain-this-value',
                },
              ],
            },
          ),
          isLeading ? 409 : 422,
        );
      });
      final dio = _createDio(
        initialAdapter: initialAdapter,
        interceptor: AuthInterceptor(
          secureStorage: storage,
          onTokenRefresh: () async {
            refreshAttempts++;
            await refreshGate.future;
            storage.accessToken = 'fresh-token';
            return true;
          },
          onSessionExpired: () {},
          retryAdapter: retryAdapter,
        ),
      );
      addTearDown(() => dio.close(force: true));

      final leading = dio.get<void>('/protected/leading');
      await _waitFor(() => refreshAttempts == 1);
      final queued = dio.get<void>('/protected/queued');
      await _waitFor(() => initialAdapter.requests.length == 2);
      refreshGate.complete();

      final failures = await Future.wait([
        _failureFrom(leading),
        _failureFrom(queued),
      ]).timeout(const Duration(seconds: 2));

      expect(refreshAttempts, 1);
      expect(failures.map((failure) => failure.code), [
        'LEADING_REPLAY_FAILED',
        'QUEUED_REPLAY_FAILED',
      ]);
      expect(
        failures.map((failure) => failure.kind),
        everyElement(ApiFailureKind.backend),
      );
      expect(failures.map((failure) => failure.statusCode), [409, 422]);
      expect(failures.map((failure) => failure.path), [
        '/protected/leading',
        '/protected/queued',
      ]);
      expect(
        failures.expand((failure) => failure.details?['errors'] as List),
        everyElement(isNot(containsPair('value', 'never-retain-this-value'))),
      );
      expect(retryAdapter.requests, hasLength(2));
      expect(
        retryAdapter.requests.map(
          (request) => request.headers['Authorization'],
        ),
        everyElement('Bearer fresh-token'),
      );
    },
  );

  test('resets refresh state after failed concurrent replays', () async {
    final storage = _Storage(accessToken: 'expired-token');
    final firstRefreshGate = Completer<void>();
    var refreshAttempts = 0;
    final initialAdapter = _Adapter(
      (options) => _jsonResponse(
        _canonicalFailure(
          code: 'TOKEN_EXPIRED',
          path: options.path,
          statusCode: 401,
        ),
        401,
      ),
    );
    final retryAdapter = _Adapter((options) {
      if (options.path == '/protected/after') {
        return _jsonResponse({'ok': true}, 200);
      }
      return _jsonResponse(
        _canonicalFailure(
          code: 'REPLAY_FAILED',
          path: options.path,
          statusCode: 409,
        ),
        409,
      );
    });
    final dio = _createDio(
      initialAdapter: initialAdapter,
      interceptor: AuthInterceptor(
        secureStorage: storage,
        onTokenRefresh: () async {
          refreshAttempts++;
          if (refreshAttempts == 1) {
            await firstRefreshGate.future;
          }
          storage.accessToken = 'fresh-token-$refreshAttempts';
          return true;
        },
        onSessionExpired: () {},
        retryAdapter: retryAdapter,
      ),
    );
    addTearDown(() => dio.close(force: true));

    final first = dio.get<void>('/protected/one');
    await _waitFor(() => refreshAttempts == 1);
    final second = dio.get<void>('/protected/two');
    await _waitFor(() => initialAdapter.requests.length == 2);
    firstRefreshGate.complete();
    await Future.wait([
      _failureFrom(first),
      _failureFrom(second),
    ]).timeout(const Duration(seconds: 2));

    final laterResponse = await dio
        .get<Map<String, dynamic>>('/protected/after')
        .timeout(const Duration(seconds: 2));

    expect(laterResponse.data, {'ok': true});
    expect(refreshAttempts, 2);
    expect(
      retryAdapter.requests.last.headers['Authorization'],
      'Bearer fresh-token-2',
    );
  });
}

Dio _createDio({
  required HttpClientAdapter initialAdapter,
  required AuthInterceptor interceptor,
}) {
  final dio = Dio(BaseOptions(baseUrl: 'https://api.example.test'));
  dio.httpClientAdapter = initialAdapter;
  dio.interceptors.add(
    InterceptorsWrapper(
      onError: (error, handler) {
        handler.next(error.copyWith(error: ApiErrorMapper.toFailure(error)));
      },
    ),
  );
  dio.interceptors.add(interceptor);
  return dio;
}

Future<ApiFailure> _failureFrom(Future<Response<void>> request) async {
  try {
    await request;
    throw TestFailure('Expected the replayed request to fail.');
  } on DioException catch (error) {
    expect(error.error, isA<ApiFailure>());
    return ApiErrorMapper.toFailure(error);
  }
}

Future<void> _waitFor(bool Function() condition) async {
  final deadline = DateTime.now().add(const Duration(seconds: 2));
  while (!condition()) {
    if (DateTime.now().isAfter(deadline)) {
      throw TimeoutException('Condition was not met before the deadline.');
    }
    await Future<void>.delayed(Duration.zero);
  }
}

Map<String, dynamic> _canonicalFailure({
  required String code,
  required String path,
  required int statusCode,
  Map<String, dynamic>? details,
}) => {
  'statusCode': statusCode,
  'code': code,
  'message': 'Request failed',
  'timestamp': '2026-09-23T12:00:00.000Z',
  'path': path,
  if (details != null) 'details': details,
};

ResponseBody _jsonResponse(Object data, int statusCode) =>
    ResponseBody.fromString(
      jsonEncode(data),
      statusCode,
      headers: const {
        'content-type': ['application/json'],
      },
    );

class _Adapter implements HttpClientAdapter {
  final ResponseBody Function(RequestOptions options) _respond;
  final requests = <RequestOptions>[];

  _Adapter(this._respond);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return _respond(options);
  }

  @override
  void close({bool force = false}) {}
}

class _Storage implements SecureStoragePort {
  String? accessToken;

  _Storage({this.accessToken});

  @override
  Future<String?> getAccessToken() async => accessToken;

  @override
  Future<bool> getBiometricEnabled() async => false;

  @override
  Future<String?> getRefreshToken() async => null;

  @override
  Future<AuthTokens?> getTokens() async => null;

  @override
  Future<User?> getUser() async => null;

  @override
  Future<void> clearAll() async {}

  @override
  Future<void> clearBiometricPreference() async {}

  @override
  Future<void> clearTokens() async {}

  @override
  Future<void> clearUser() async {}

  @override
  Future<void> saveBiometricEnabled(bool enabled) async {}

  @override
  Future<void> saveTokens(AuthTokens tokens) async {}

  @override
  Future<void> saveUser(User user) async {}
}
