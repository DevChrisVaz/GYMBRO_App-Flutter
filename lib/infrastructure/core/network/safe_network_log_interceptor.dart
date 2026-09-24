import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'api_error_mapper.dart';

/// Debug-only network telemetry that never serializes transport payloads.
class SafeNetworkLogInterceptor extends Interceptor {
  final void Function(String message) _logPrint;

  SafeNetworkLogInterceptor({void Function(String message)? logPrint})
    : _logPrint = logPrint ?? debugPrint;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    _logPrint(
      '[HTTP] request method=${options.method} path=${options.uri.path}',
    );
    handler.next(options);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    final request = response.requestOptions;
    _logPrint(
      '[HTTP] response method=${request.method} path=${request.uri.path}'
      ' status=${response.statusCode}',
    );
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final request = err.requestOptions;
    final failure = ApiErrorMapper.toFailure(err);
    final status = err.response?.statusCode ?? failure.statusCode;
    _logPrint(
      '[HTTP] failure method=${request.method} path=${request.uri.path}'
      '${status == null ? '' : ' status=$status'}'
      ' kind=${failure.kind.name} code=${failure.code}',
    );
    handler.next(err);
  }
}
