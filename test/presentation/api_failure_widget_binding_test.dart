import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymbro/application/auth/ports/auth_repository_port.dart';
import 'package:gymbro/application/auth/ports/secure_storage_port.dart';
import 'package:gymbro/application/review/state/review_notifier.dart';
import 'package:gymbro/domain/auth/auth.dart';
import 'package:gymbro/domain/review/entities/review.dart';
import 'package:gymbro/domain/review/repositories/review_repository.dart';
import 'package:gymbro/infrastructure/core/network/api_failure.dart';
import 'package:gymbro/infrastructure/presentation/ui/organisms/review_submission_bottom_sheet.dart';
import 'package:gymbro/infrastructure/presentation/ui/pages/auth/registration_page.dart';
import 'package:gymbro/infrastructure/providers/auth_providers.dart';
import 'package:gymbro/infrastructure/providers/core_providers.dart';

void main() {
  testWidgets(
    'registration renders safe backend validation details without metadata or values',
    (tester) async {
      final failure = _failure(
        code: 'VALIDATION_ERROR',
        message: 'Please correct the form.',
        path: '/app/auth/register',
        details: {
          'messages': ['Email address is invalid.'],
          'errors': [
            {
              'field': 'email',
              'message': 'Email address is invalid.',
              'value': 'member@example.com',
            },
          ],
        },
      );

      final container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(_AuthRepository(failure)),
          secureStorageProvider.overrideWithValue(_Storage()),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: RegistrationPage()),
        ),
      );
      await tester.pump();
      await container.read(authNotifierProvider.notifier).register(
        fullName: 'Member',
        email: 'member@example.com',
        password: 'ValidPass1!',
        dateOfBirth: DateTime(1990, 1, 1),
      );
      await tester.pump();

      expect(find.text('Please correct the form.'), findsOneWidget);
      expect(find.text('Email address is invalid.'), findsOneWidget);
      expect(find.text('2026-09-23T12:00:00.000Z'), findsNothing);
      expect(find.text('/app/auth/register'), findsNothing);
      expect(find.text('member@example.com'), findsNothing);
    },
  );

  testWidgets('review submission renders the typed forbidden message', (
    tester,
  ) async {
    final failure = _failure(
      code: 'FORBIDDEN',
      message: 'Only active members may submit a review.',
      path: '/app/gyms/gym-1/reviews',
      details: {
        'value': 'private-review-content',
      },
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          reviewRepositoryProvider.overrideWithValue(_ReviewRepository(failure)),
        ],
        child: const MaterialApp(
          home: Scaffold(body: ReviewSubmissionBottomSheet(gymId: 'gym-1')),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.byIcon(Icons.star_border).first);
    await tester.pump();
    await tester.tap(find.text('Submit Review'));
    await tester.pump();

    expect(find.text('Only active members may submit a review.'), findsOneWidget);
    expect(find.text('DioException'), findsNothing);
    expect(find.text('private-review-content'), findsNothing);
    expect(find.text('/app/gyms/gym-1/reviews'), findsNothing);
  });
}

ApiFailure _failure({
  required String code,
  required String message,
  required String path,
  Map<String, dynamic>? details,
}) {
  final options = RequestOptions(path: path);
  return ApiFailure.fromDio(
    DioException.badResponse(
      statusCode: code == 'FORBIDDEN' ? 403 : 422,
      requestOptions: options,
      response: Response<Map<String, dynamic>>(
        requestOptions: options,
        statusCode: code == 'FORBIDDEN' ? 403 : 422,
        data: {
          'statusCode': code == 'FORBIDDEN' ? 403 : 422,
          'code': code,
          'message': message,
          'timestamp': '2026-09-23T12:00:00.000Z',
          'path': path,
          if (details != null) 'details': details,
        },
      ),
    ),
  );
}

class _AuthRepository extends Fake implements AuthRepositoryPort {
  final ApiFailure failure;

  _AuthRepository(this.failure);

  @override
  Future<AuthResult<LoginSuccessResult>> register({
    required String fullName,
    required String email,
    required String password,
    required DateTime dateOfBirth,
    required DateTime termsAcceptedAt,
    required String ipAddress,
    required String userAgent,
  }) async => AuthFailure(failure);
}

class _Storage extends Fake implements SecureStoragePort {
  @override
  Future<AuthTokens?> getTokens() async => null;
}

class _ReviewRepository extends Fake implements ReviewRepository {
  final ApiFailure failure;

  _ReviewRepository(this.failure);

  @override
  Future<Review?> getUserReviewForGym(String gymId) async => null;

  @override
  Future<Review> submitReview(SubmitReviewRequest request) async =>
      throw failure;
}
