import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymbro/infrastructure/core/network/api_client.dart';
import 'package:gymbro/infrastructure/core/network/api_error_mapper.dart';
import 'package:gymbro/infrastructure/core/network/safe_network_log_interceptor.dart';

void main() {
  test(
    'debug network logging redacts validation values and request data',
    () async {
      final logs = <String>[];
      final dio = Dio(BaseOptions(baseUrl: 'https://api.example.test'));
      dio.httpClientAdapter = _ValidationFailureAdapter();
      dio.interceptors.add(
        InterceptorsWrapper(
          onError: (error, handler) {
            handler.next(
              error.copyWith(error: ApiErrorMapper.toFailure(error)),
            );
          },
        ),
      );
      dio.interceptors.add(SafeNetworkLogInterceptor(logPrint: logs.add));
      addTearDown(() => dio.close(force: true));

      await expectLater(
        dio.post<void>(
          '/app/auth/register?invite=never-log-query',
          data: {'password': 'never-log-body'},
          options: Options(
            headers: {'Authorization': 'Bearer never-log-token'},
          ),
        ),
        throwsA(isA<DioException>()),
      );

      expect(logs, [
        '[HTTP] request method=POST path=/app/auth/register',
        '[HTTP] failure method=POST path=/app/auth/register status=400 kind=backend code=VALIDATION_ERROR',
      ]);
      final serializedLogs = logs.join('\n');
      expect(serializedLogs, isNot(contains('never-log-validation-value')));
      expect(serializedLogs, isNot(contains('never-log-query')));
      expect(serializedLogs, isNot(contains('never-log-body')));
      expect(serializedLogs, isNot(contains('never-log-token')));
      expect(serializedLogs, isNot(contains('/backend/private/path')));
      expect(serializedLogs, isNot(contains('2026-09-23')));
    },
  );

  test('ApiClient does not install Dio raw logging', () {
    final dio = ApiClient.createDio(baseUrl: 'https://api.example.test');
    addTearDown(() => dio.close(force: true));

    expect(dio.interceptors.whereType<LogInterceptor>(), isEmpty);
  });
}

class _ValidationFailureAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async => ResponseBody.fromString(
    jsonEncode({
      'statusCode': 400,
      'code': 'VALIDATION_ERROR',
      'message': 'Please correct the highlighted fields',
      'timestamp': '2026-09-23T12:00:00.000Z',
      'path': '/backend/private/path',
      'details': {
        'errors': [
          {
            'field': 'email',
            'message': 'Email is invalid',
            'value': 'never-log-validation-value',
          },
        ],
      },
    }),
    400,
    headers: const {
      'content-type': ['application/json'],
    },
  );

  @override
  void close({bool force = false}) {}
}
