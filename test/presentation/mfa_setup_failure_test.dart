import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymbro/application/auth/ports/auth_repository_port.dart';
import 'package:gymbro/application/auth/ports/secure_storage_port.dart';
import 'package:gymbro/domain/auth/auth.dart';
import 'package:gymbro/infrastructure/core/network/api_failure.dart';
import 'package:gymbro/infrastructure/presentation/ui/pages/auth/mfa_setup_page.dart';
import 'package:gymbro/infrastructure/providers/auth_providers.dart';
import 'package:gymbro/infrastructure/providers/core_providers.dart';

void main() {
  testWidgets('MFA setup initiation failure remains retryable and visible', (
    tester,
  ) async {
    await tester.pumpWidget(
      _appWith(
        _MfaRepository(
          initiate: AuthFailure(
            ApiFailure.local(
              kind: ApiFailureKind.network,
              code: 'NETWORK_ERROR',
              message: 'MFA setup is temporarily unavailable.',
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('MFA setup is temporarily unavailable.'), findsOneWidget);
    expect(find.text('Try Again'), findsOneWidget);
    expect(find.text('Set Up Two-Factor Authentication'), findsNothing);
  });

  testWidgets(
    'MFA completion displays its typed failure instead of fallback text',
    (tester) async {
      await tester.pumpWidget(
        _appWith(
          _MfaRepository(
            initiate: const AuthSuccess(
              MfaSetup(
                secret: 'ABCDEF',
                qrCodeUri: 'otpauth://totp/GYMBRO?secret=ABCDEF',
                mfaToken: 'mfa-token',
              ),
            ),
            complete: AuthFailure(
              ApiFailure.local(
                kind: ApiFailureKind.network,
                code: 'NETWORK_ERROR',
                message: 'The verification service is unavailable.',
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final nextButton = find.text('Next: Verify Code');
      await tester.ensureVisible(nextButton);
      await tester.tap(nextButton);
      await tester.pump();
      for (var index = 0; index < 6; index++) {
        await tester.enterText(find.byType(TextField).at(index), '$index');
      }
      await tester.pump();

      expect(
        find.text('The verification service is unavailable.'),
        findsOneWidget,
      );
      expect(find.text('Invalid code. Please try again.'), findsNothing);
    },
  );
}

Widget _appWith(AuthRepositoryPort repository) => ProviderScope(
  overrides: [
    authRepositoryProvider.overrideWithValue(repository),
    secureStorageProvider.overrideWithValue(_Storage()),
  ],
  child: const MaterialApp(home: MfaSetupPage()),
);

class _MfaRepository extends Fake implements AuthRepositoryPort {
  final AuthResult<MfaSetup> initiate;
  final AuthResult<MfaBackupCodes> complete;

  _MfaRepository({required this.initiate, AuthResult<MfaBackupCodes>? complete})
    : complete =
          complete ??
          AuthFailure(
            ApiFailure.local(
              kind: ApiFailureKind.network,
              code: 'NETWORK_ERROR',
              message: 'MFA verification is unavailable.',
            ),
          );

  @override
  Future<AuthResult<MfaSetup>> initiateMfaSetup() async => initiate;

  @override
  Future<AuthResult<MfaBackupCodes>> completeMfaSetup({
    required String mfaToken,
    required String totpCode,
    required String ipAddress,
    required String userAgent,
  }) async => complete;
}

class _Storage extends Fake implements SecureStoragePort {
  @override
  Future<AuthTokens?> getTokens() async => null;
}
