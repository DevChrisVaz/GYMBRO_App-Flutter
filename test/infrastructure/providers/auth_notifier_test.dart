import 'package:flutter_test/flutter_test.dart';
import 'package:gymbro/application/auth/ports/auth_repository_port.dart';
import 'package:gymbro/application/auth/ports/secure_storage_port.dart';
import 'package:gymbro/domain/auth/auth.dart';
import 'package:gymbro/infrastructure/core/network/api_failure.dart';
import 'package:gymbro/infrastructure/providers/auth_notifier.dart';
import 'package:gymbro/infrastructure/providers/auth_state.dart';

void main() {
  test('login retains the original typed failure in auth state', () async {
    final failure = ApiFailure.local(
      kind: ApiFailureKind.network,
      code: 'NETWORK_ERROR',
      message: 'Unable to connect safely.',
    );
    final notifier = AuthNotifier(
      authRepository: _Repository(failure),
      secureStorage: _Storage(),
    );

    await notifier.login(email: 'member@example.com', password: 'password');

    final state = notifier.state as AuthError;
    expect(identical(state.failure, failure), isTrue);
    expect(state.message, 'Unable to connect safely.');
  });

  test('session expiry remains a deliberate re-authentication state', () {
    final notifier = AuthNotifier(
      authRepository: _Repository(ApiFailure.network()),
      secureStorage: _Storage(),
    );

    notifier.handleSessionExpired();

    expect(notifier.state, isA<AuthUnauthenticated>());
    expect(
      (notifier.state as AuthUnauthenticated).message,
      'Session expired. Please login again.',
    );
  });
}

class _Repository extends Fake implements AuthRepositoryPort {
  final ApiFailure failure;

  _Repository(this.failure);

  @override
  Future<AuthResult<LoginResult>> login({
    required String email,
    required String password,
    required String ipAddress,
    required String userAgent,
    String? deviceId,
  }) async => AuthFailure(failure);
}

class _Storage extends Fake implements SecureStoragePort {
  @override
  Future<AuthTokens?> getTokens() async => null;

  @override
  Future<void> clearAll() async {}

  @override
  Future<void> clearBiometricPreference() async {}
}
