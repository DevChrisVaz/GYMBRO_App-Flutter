import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymbro/infrastructure/core/network/api_failure.dart';
import 'package:gymbro/infrastructure/presentation/error/api_failure_presenter.dart';
import 'package:gymbro/application/subscription/state/checkout_notifier.dart';

void main() {
  test('presents only the safe backend message and validation summaries', () {
    final failure = _validationFailure();

    expect(ApiFailurePresenter.messageFor(failure), 'Please correct the form.');
    expect(
      ApiFailurePresenter.validationMessagesFor(failure),
      ['Email address is invalid.'],
    );
    expect(ApiFailurePresenter.fieldErrorsFor(failure), {
      'email': ['Email address is invalid.'],
    });

    final visible = [
      ApiFailurePresenter.messageFor(failure),
      ...ApiFailurePresenter.validationMessagesFor(failure),
      ...ApiFailurePresenter.fieldErrorsFor(failure).values.expand((it) => it),
    ].join(' ');
    expect(visible, isNot(contains('2026-09-23')));
    expect(visible, isNot(contains('/app/auth/register')));
    expect(visible, isNot(contains('member@example.com')));
  });

  test('uses a generic safe message for an untyped exception', () {
    expect(
      ApiFailurePresenter.messageFor(Exception('socket exception /secret')),
      'An unexpected error occurred. Please try again.',
    );
  });

  test('subscription payment failure retains its typed failure for presentation', () {
    final failure = ApiFailure.local(
      kind: ApiFailureKind.network,
      code: 'PAYMENT_UNAVAILABLE',
      message: 'Payment processing is temporarily unavailable.',
    );

    final visible = CheckoutState.failure(failure).when(
      initial: () => '',
      loading: () => '',
      planSelected: (_, _, _, _, _) => '',
      paymentMethodSelected: (_, _, _, _, _, _) => '',
      cashPaymentSelected: (_, _, _, _, _) => '',
      processing: () => '',
      success: (_) => '',
      failure: (stateFailure) => ApiFailurePresenter.messageFor(stateFailure),
    );

    expect(visible, 'Payment processing is temporarily unavailable.');
  });
}

ApiFailure _validationFailure() {
  final options = RequestOptions(path: '/app/auth/register');
  return ApiFailure.fromDio(
    DioException.badResponse(
      statusCode: 422,
      requestOptions: options,
      response: Response<Map<String, dynamic>>(
        requestOptions: options,
        statusCode: 422,
        data: {
          'statusCode': 422,
          'code': 'VALIDATION_ERROR',
          'message': 'Please correct the form.',
          'timestamp': '2026-09-23T12:00:00.000Z',
          'path': '/app/auth/register',
          'details': {
            'messages': ['Email address is invalid.'],
            'errors': [
              {
                'field': 'email',
                'message': 'Email address is invalid.',
                'value': 'member@example.com',
              },
            ],
          },
        },
      ),
    ),
  );
}
