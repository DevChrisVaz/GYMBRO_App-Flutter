import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymbro/application/auth/ports/auth_repository_port.dart';
import 'package:gymbro/application/auth/ports/secure_storage_port.dart';
import 'package:gymbro/domain/auth/auth.dart';
import 'package:gymbro/infrastructure/core/network/api_failure.dart';
import 'package:gymbro/infrastructure/providers/auth_notifier.dart';

void main() {
  final networkFailure = ApiFailure.network();

  AuthNotifier notifierFor(String code) => AuthNotifier(
    authRepository: _FailingAuthRepository(_failureFor(code)),
    secureStorage: const _Storage(),
  );

  test(
    'password reset keeps ordinary failures while concealing NOT_FOUND',
    () async {
      final unavailable = notifierFor(networkFailure.code);
      final missingAccount = notifierFor('NOT_FOUND');

      final unavailableOutcome = await unavailable.requestPasswordReset(
        email: 'member@example.com',
      );
      final concealedOutcome = await missingAccount.requestPasswordReset(
        email: 'member@example.com',
      );

      expect(unavailableOutcome, isA<AuthFailure<void>>());
      expect((unavailableOutcome as AuthFailure).failure.code, 'NETWORK_ERROR');
      expect(concealedOutcome, isA<AuthSuccess<void>>());
    },
  );

  test(
    'auth notifier methods retain backend failures as typed outcomes',
    () async {
      final notifier = notifierFor('VALIDATION_ERROR');

      final reset = await notifier.resetPassword(
        token: 'reset-token',
        newPassword: 'ValidPassword1!',
      );
      final initiate = await notifier.initiateMfaSetup();
      final complete = await notifier.completeMfaSetup(
        mfaToken: 'mfa-token',
        totpCode: '123456',
      );
      final disable = await notifier.disableMfa(password: 'password');
      final profile = await notifier.updateProfile(fullName: 'Member');

      for (final outcome in [reset, initiate, complete, disable, profile]) {
        expect(outcome, isA<AuthFailure<Object?>>());
        expect((outcome as AuthFailure).failure.code, 'VALIDATION_ERROR');
      }
    },
  );
}

ApiFailure _failureFor(String code) {
  if (code != 'NOT_FOUND') {
    return ApiFailure.local(
      kind: ApiFailureKind.network,
      code: code,
      message: 'Request failed safely',
    );
  }

  final options = RequestOptions(path: '/app/auth/password/request-reset');
  return ApiFailure.fromDio(
    DioException.badResponse(
      statusCode: 404,
      requestOptions: options,
      response: Response<Map<String, dynamic>>(
        requestOptions: options,
        statusCode: 404,
        data: {
          'statusCode': 404,
          'code': 'NOT_FOUND',
          'message': 'Account not found',
          'timestamp': '2026-09-23T12:00:00.000Z',
          'path': '/app/auth/password/request-reset',
        },
      ),
    ),
  );
}

class _FailingAuthRepository implements AuthRepositoryPort {
  final ApiFailure _failure;

  const _FailingAuthRepository(this._failure);

  Future<AuthResult<T>> _result<T>() async => AuthFailure<T>(_failure);

  @override
  Future<AuthResult<MfaBackupCodes>> completeMfaSetup({
    required String mfaToken,
    required String totpCode,
    required String ipAddress,
    required String userAgent,
  }) => _result();

  @override
  Future<AuthResult<void>> disableMfa({
    required String password,
    required String ipAddress,
    required String userAgent,
  }) => _result();

  @override
  Future<AuthResult<User>> getCurrentUser() => _result();

  @override
  Future<AuthResult<MfaSetup>> initiateMfaSetup() => _result();

  @override
  Future<AuthResult<LoginResult>> login({
    required String email,
    required String password,
    required String ipAddress,
    required String userAgent,
    String? deviceId,
  }) => _result();

  @override
  Future<AuthResult<void>> logout({
    required String sessionId,
    required bool allDevices,
  }) => _result();

  @override
  Future<AuthResult<LoginSuccessResult>> register({
    required String fullName,
    required String email,
    required String password,
    required DateTime dateOfBirth,
    required DateTime termsAcceptedAt,
    required String ipAddress,
    required String userAgent,
  }) => _result();

  @override
  Future<AuthResult<AuthTokens>> refreshTokens({
    required String refreshToken,
    required String ipAddress,
    required String userAgent,
  }) => _result();

  @override
  Future<AuthResult<void>> requestPasswordReset({
    required String email,
    required String ipAddress,
    required String userAgent,
  }) => _result();

  @override
  Future<AuthResult<void>> resetPassword({
    required String token,
    required String newPassword,
    required String ipAddress,
    required String userAgent,
  }) => _result();

  @override
  Future<AuthResult<User>> updateProfile({
    String? fullName,
    String? phoneNumber,
    String? avatarUrl,
  }) => _result();

  @override
  Future<AuthResult<LoginSuccessResult>> verifyMfa({
    required String mfaToken,
    required String code,
    required String ipAddress,
    required String userAgent,
    String? deviceId,
  }) => _result();
}

class _Storage implements SecureStoragePort {
  const _Storage();

  @override
  Future<String?> getAccessToken() async => null;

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
