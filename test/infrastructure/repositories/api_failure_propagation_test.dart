import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymbro/application/auth/ports/auth_repository_port.dart';
import 'package:gymbro/domain/access/access.dart';
import 'package:gymbro/infrastructure/access/repositories/access_repository_impl.dart';
import 'package:gymbro/infrastructure/auth/repositories/auth_repository_impl.dart';
import 'package:gymbro/infrastructure/core/network/api_failure.dart';
import 'package:gymbro/infrastructure/gym/repositories/gym_repository_impl.dart';
import 'package:gymbro/infrastructure/subscription/repositories/plan_repository_impl.dart';

void main() {
  group('repository API failure propagation', () {
    test(
      'auth retains the canonical backend code instead of a legacy error',
      () async {
        final repository = AuthRepositoryImpl(
          dio: _dioRespondingWith(
            _canonicalFailure(
              statusCode: 401,
              code: 'INVALID_CREDENTIALS',
              message: 'Invalid credentials',
              path: '/app/auth/login',
            ),
          ),
        );

        final result = await repository.login(
          email: 'member@example.com',
          password: 'password',
          ipAddress: 'mobile',
          userAgent: 'test',
        );

        expect(result, isA<AuthFailure<Object?>>());
        final failure = (result as AuthFailure).failure;
        expect(failure.code, 'INVALID_CREDENTIALS');
        expect(failure.statusCode, 401);
        expect(failure.message, 'Invalid credentials');
      },
    );

    test(
      'password reset conceals only the documented NOT_FOUND response',
      () async {
        final missingAccount = AuthRepositoryImpl(
          dio: _dioRespondingWith(
            _canonicalFailure(
              statusCode: 404,
              code: 'NOT_FOUND',
              message: 'Account not found',
              path: '/app/auth/password/request-reset',
            ),
          ),
        );
        final unrelatedFailure = AuthRepositoryImpl(
          dio: _dioRespondingWith(
            _canonicalFailure(
              statusCode: 404,
              code: 'ROUTE_NOT_FOUND',
              message: 'Route not found',
              path: '/app/auth/password/request-reset',
            ),
          ),
        );

        final concealed = await missingAccount.requestPasswordReset(
          email: 'member@example.com',
          ipAddress: 'mobile',
          userAgent: 'test',
        );
        final visible = await unrelatedFailure.requestPasswordReset(
          email: 'member@example.com',
          ipAddress: 'mobile',
          userAgent: 'test',
        );

        expect(concealed, isA<AuthSuccess<void>>());
        expect(visible, isA<AuthFailure<void>>());
        expect((visible as AuthFailure).failure.code, 'ROUTE_NOT_FOUND');
      },
    );

    test(
      'gym details returns null only for the documented NOT_FOUND sentinel',
      () async {
        final missingGym = GymRepositoryImpl(
          dio: _dioRespondingWith(
            _canonicalFailure(
              statusCode: 404,
              code: 'NOT_FOUND',
              message: 'Gym not found',
              path: '/gyms/gym-1',
            ),
          ),
        );
        final unrelatedFailure = GymRepositoryImpl(
          dio: _dioRespondingWith(
            _canonicalFailure(
              statusCode: 404,
              code: 'ROUTE_NOT_FOUND',
              message: 'Route not found',
              path: '/gyms/gym-1',
            ),
          ),
        );

        expect(await missingGym.getGymById('gym-1'), isNull);
        await expectLater(
          unrelatedFailure.getGymById('gym-1'),
          throwsA(_apiFailure(statusCode: 404, code: 'ROUTE_NOT_FOUND')),
        );
      },
    );

    test(
      'access endpoints propagate 404 failures instead of production fakes',
      () async {
        final repository = AccessRepositoryImpl(
          dio: _dioRespondingWith(
            _canonicalFailure(
              statusCode: 404,
              code: 'NOT_FOUND',
              message: 'Access endpoint not found',
              path: '/access/qr/generate',
            ),
          ),
        );

        await expectLater(
          repository.generateQRCode(
            const GenerateQRRequest(
              gymId: 'gym-1',
              subscriptionId: 'subscription-1',
              deviceFingerprint: 'device-1',
            ),
          ),
          throwsA(_apiFailure(statusCode: 404, code: 'NOT_FOUND')),
        );
        await expectLater(
          repository.getAccessLogs(gymId: 'gym-1'),
          throwsA(_apiFailure(statusCode: 404, code: 'NOT_FOUND')),
        );
        await expectLater(
          repository.getAllAccessLogs(),
          throwsA(_apiFailure(statusCode: 404, code: 'NOT_FOUND')),
        );
      },
    );

    test(
      'subscription validation exposes its backend message and code',
      () async {
        final repository = PlanRepositoryImpl(
          dio: _dioRespondingWith(
            _canonicalFailure(
              statusCode: 400,
              code: 'VALIDATION_ERROR',
              message: 'Gym ID is invalid',
              path: '/gyms/gym-1/plans',
              details: const {
                'messages': ['Gym ID is invalid'],
              },
            ),
          ),
        );

        await expectLater(
          repository.getPlansForGym('gym-1'),
          throwsA(
            _apiFailure(
              statusCode: 400,
              code: 'VALIDATION_ERROR',
              message: 'Gym ID is invalid',
            ),
          ),
        );
      },
    );
  });
}

Dio _dioRespondingWith(Map<String, dynamic> body) {
  final dio = Dio(BaseOptions(baseUrl: 'https://api.example.test'));
  dio.httpClientAdapter = _QueueAdapter([
    (_) => _jsonResponse(body, body['statusCode'] as int),
    (_) => _jsonResponse(body, body['statusCode'] as int),
    (_) => _jsonResponse(body, body['statusCode'] as int),
  ]);
  return dio;
}

Map<String, dynamic> _canonicalFailure({
  required int statusCode,
  required String code,
  required String message,
  required String path,
  Map<String, dynamic>? details,
}) => {
  'statusCode': statusCode,
  'code': code,
  'message': message,
  'timestamp': '2026-09-23T12:00:00.000Z',
  'path': path,
  if (details != null) 'details': details,
};

ResponseBody _jsonResponse(Object body, int statusCode) =>
    ResponseBody.fromString(
      jsonEncode(body),
      statusCode,
      headers: const {
        'content-type': ['application/json'],
      },
    );

Matcher _apiFailure({
  required int statusCode,
  required String code,
  String? message,
}) => isA<ApiFailure>()
    .having((failure) => failure.statusCode, 'statusCode', statusCode)
    .having((failure) => failure.code, 'code', code)
    .having((failure) => failure.message, 'message', message ?? anything);

class _QueueAdapter implements HttpClientAdapter {
  final List<FutureOr<ResponseBody> Function(RequestOptions)> _responses;

  _QueueAdapter(this._responses);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (_responses.isEmpty) {
      throw StateError(
        'No response queued for ${options.method} ${options.path}',
      );
    }
    return await _responses.removeAt(0)(options);
  }

  @override
  void close({bool force = false}) {}
}
