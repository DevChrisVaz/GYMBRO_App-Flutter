import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymbro/infrastructure/core/network/api_error_mapper.dart';
import 'package:gymbro/infrastructure/core/network/api_failure.dart';

void main() {
  final requestOptions = RequestOptions(path: '/auth/login');

  DioException responseError(Object? data, {int statusCode = 400}) =>
      DioException.badResponse(
        statusCode: statusCode,
        requestOptions: requestOptions,
        response: Response<Object?>(
          requestOptions: requestOptions,
          statusCode: statusCode,
          data: data,
        ),
      );

  group('ApiFailure.fromDio', () {
    test('retains a complete canonical backend failure', () {
      final failure = ApiFailure.fromDio(
        responseError({
          'statusCode': 401,
          'code': 'INVALID_CREDENTIALS',
          'message': 'Invalid credentials',
          'timestamp': '2026-09-23T12:00:00.000Z',
          'path': '/auth/login',
          'details': {'attemptsRemaining': 2},
        }, statusCode: 401),
      );

      expect(failure.kind, ApiFailureKind.backend);
      expect(failure.code, 'INVALID_CREDENTIALS');
      expect(failure.statusCode, 401);
      expect(failure.path, '/auth/login');
      expect(failure.timestamp, DateTime.parse('2026-09-23T12:00:00.000Z'));
      expect(failure.details, {'attemptsRemaining': 2});
      expect(failure.displayMessage, 'Invalid credentials');
    });

    test('projects validation messages without exposing detail values', () {
      final failure = ApiFailure.fromDio(
        responseError({
          'statusCode': 400,
          'code': 'VALIDATION_ERROR',
          'message': 'Please correct the highlighted fields',
          'timestamp': '2026-09-23T12:00:00.000Z',
          'path': '/auth/register',
          'details': {
            'messages': ['Email is invalid', 42],
            'errors': [
              {
                'field': 'email',
                'message': 'Already registered',
                'value': 'secret@example.com',
              },
              {
                'field': 'password',
                'message': 'Too short',
                'value': 'do-not-project',
              },
              {'field': 42, 'message': 'Ignored'},
            ],
          },
        }),
      );

      expect(failure.validationMessages, ['Email is invalid']);
      expect(failure.fieldErrors, {
        'email': ['Already registered'],
        'password': ['Too short'],
      });
      expect(failure.details, {
        'messages': ['Email is invalid', 42],
        'errors': [
          {'field': 'email', 'message': 'Already registered'},
          {'field': 'password', 'message': 'Too short'},
          {'field': 42, 'message': 'Ignored'},
        ],
      });
      expect(
        failure.fieldErrors.values.expand((messages) => messages),
        isNot(contains('secret@example.com')),
      );
      expect(
        failure.fieldErrors.values.expand((messages) => messages),
        isNot(contains('do-not-project')),
      );
    });

    test('treats a malformed response body as a stable local failure', () {
      final failure = ApiFailure.fromDio(
        responseError({'message': 'This is not an envelope'}),
      );

      expect(failure.kind, ApiFailureKind.malformed);
      expect(failure.code, 'MALFORMED_RESPONSE');
      expect(failure.statusCode, isNull);
      expect(
        failure.displayMessage,
        'The server returned an invalid error response.',
      );
    });

    test('requires every canonical wire field before trusting a response', () {
      final failure = ApiFailure.fromDio(
        responseError({
          'statusCode': 400,
          'code': 'VALIDATION_ERROR',
          'message': 'Please correct the highlighted fields',
          'path': '/auth/register',
        }),
      );

      expect(failure.kind, ApiFailureKind.malformed);
      expect(failure.code, 'MALFORMED_RESPONSE');
    });

    test('does not accept a legacy error body as a backend failure', () {
      final failure = ApiFailure.fromDio(
        responseError({'error': 'INVALID_CREDENTIALS'}, statusCode: 401),
      );

      expect(failure.kind, ApiFailureKind.malformed);
      expect(failure.code, 'MALFORMED_RESPONSE');
    });

    test('maps timeouts to a stable local failure', () {
      final failure = ApiFailure.fromDio(
        DioException.connectionTimeout(
          timeout: const Duration(seconds: 30),
          requestOptions: requestOptions,
        ),
      );

      expect(failure.kind, ApiFailureKind.timeout);
      expect(failure.code, 'REQUEST_TIMEOUT');
      expect(failure.statusCode, isNull);
    });

    test('maps connection failures to a stable local failure', () {
      final failure = ApiFailure.fromDio(
        DioException.connectionError(
          requestOptions: requestOptions,
          reason: 'socket disconnected',
        ),
      );

      expect(failure.kind, ApiFailureKind.network);
      expect(failure.code, 'NETWORK_ERROR');
      expect(failure.statusCode, isNull);
    });

    test('maps cancellations to a stable local failure', () {
      final failure = ApiFailure.fromDio(
        DioException.requestCancelled(
          requestOptions: requestOptions,
          reason: 'dismissed',
        ),
      );

      expect(failure.kind, ApiFailureKind.cancelled);
      expect(failure.code, 'REQUEST_CANCELLED');
      expect(failure.statusCode, isNull);
    });
  });

  test('maps unknown thrown values to a stable local failure', () {
    final failure = ApiErrorMapper.toFailure(StateError('socket disconnected'));

    expect(failure.kind, ApiFailureKind.malformed);
    expect(failure.code, 'UNKNOWN_ERROR');
    expect(
      failure.displayMessage,
      'An unexpected error occurred. Please try again.',
    );
  });

  test('does not allow local construction of a backend failure', () {
    expect(
      () => ApiFailure.local(
        kind: ApiFailureKind.backend,
        code: 'INVALID_CREDENTIALS',
        message: 'Invalid credentials',
      ),
      throwsArgumentError,
    );
  });
}
