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
}
