import 'package:dio/dio.dart';

import 'api_failure.dart';

/// Normalizes errors before application code is allowed to inspect them.
class ApiErrorMapper {
  const ApiErrorMapper._();

  static ApiFailure toFailure(Object? error) {
    if (error is ApiFailure) {
      return error;
    }
    if (error is DioException) {
      return ApiFailure.fromDio(error);
    }
    return ApiFailure.unknown();
  }

  /// Preserves Dio's transport context while ensuring application code only
  /// receives a normalized failure through [DioException.error].
  static DioException attachFailure(DioException error) =>
      error.copyWith(error: toFailure(error));
}
