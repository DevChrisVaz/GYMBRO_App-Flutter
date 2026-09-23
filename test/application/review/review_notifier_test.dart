import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymbro/application/review/state/review_notifier.dart';
import 'package:gymbro/infrastructure/core/network/api_failure.dart';
import 'package:gymbro/infrastructure/core/network/auth_interceptor.dart';
import 'package:gymbro/infrastructure/providers/auth_providers.dart';
import 'package:gymbro/application/auth/ports/secure_storage_port.dart';
import 'package:gymbro/domain/auth/auth.dart';
import 'package:gymbro/domain/review/repositories/review_repository.dart';

void main() {
  test(
    'review writes and /mine use authenticated transport and refresh policy',
    () async {
      final storage = _Storage(accessToken: 'access-token');
      var refreshAttempts = 0;
      final dio = Dio(BaseOptions(baseUrl: 'https://api.example.test'));
      final adapter = _ReviewAdapter();
      dio.httpClientAdapter = adapter;
      dio.interceptors.add(
        AuthInterceptor(
          secureStorage: storage,
          onTokenRefresh: () async {
            refreshAttempts++;
            return false;
          },
          onSessionExpired: () {},
        ),
      );
      final container = ProviderContainer(
        overrides: [authenticatedDioProvider.overrideWithValue(dio)],
      );
      addTearDown(container.dispose);

      final repository = container.read(reviewRepositoryProvider);

      await expectLater(
        repository.submitReview(
          const SubmitReviewRequest(gymId: 'gym-1', rating: 4.5),
        ),
        throwsA(isA<ApiFailure>()),
      );
      await expectLater(
        repository.getUserReviewForGym('gym-1'),
        throwsA(isA<ApiFailure>()),
      );
      await expectLater(
        repository.deleteReview('gym-1'),
        throwsA(isA<ApiFailure>()),
      );

      expect(adapter.requests.map((request) => request.path), [
        '/app/gyms/gym-1/reviews',
        '/app/gyms/gym-1/reviews/mine',
        '/app/gyms/gym-1/reviews',
      ]);
      expect(adapter.requests.map((request) => request.method), [
        'POST',
        'GET',
        'DELETE',
      ]);
      for (final request in adapter.requests) {
        expect(request.headers['Authorization'], 'Bearer access-token');
      }
      expect(refreshAttempts, 3);
    },
  );
}

class _ReviewAdapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return ResponseBody.fromString(
      jsonEncode({
        'statusCode': 401,
        'code': 'TOKEN_EXPIRED',
        'message': 'Session expired',
        'timestamp': '2026-09-23T12:00:00.000Z',
        'path': options.path,
      }),
      401,
      headers: const {
        'content-type': ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _Storage implements SecureStoragePort {
  final String? accessToken;

  const _Storage({this.accessToken});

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
