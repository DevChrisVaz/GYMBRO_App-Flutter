import '../../core/network/api_error_mapper.dart';
import '../../core/network/api_failure.dart';

/// Projects normalized API failures into data that is safe for UI rendering.
///
/// Do not render an exception directly: its string representation can contain
/// transport details, backend paths, timestamps, or submitted values.
abstract final class ApiFailurePresenter {
  static const String _fallbackMessage =
      'An unexpected error occurred. Please try again.';

  static ApiFailure failureFor(Object? error) => ApiErrorMapper.toFailure(error);

  static String messageFor(Object? error) {
    if (error is ApiFailure) {
      return error.displayMessage;
    }
    return _fallbackMessage;
  }

  static List<String> validationMessagesFor(Object? error) {
    if (error is! ApiFailure) return const [];
    return error.validationMessages;
  }

  static Map<String, List<String>> fieldErrorsFor(Object? error) {
    if (error is! ApiFailure) return const {};
    return error.fieldErrors;
  }
}
