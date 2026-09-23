import 'dart:collection';

import 'package:dio/dio.dart';

/// The only failure shape exposed by the HTTP transport layer.
enum ApiFailureKind { backend, network, timeout, cancelled, malformed }

class ApiFailure implements Exception {
  final ApiFailureKind kind;
  final int? statusCode;
  final String code;
  final String message;
  final DateTime? timestamp;
  final String? path;
  final Map<String, dynamic>? details;

  const ApiFailure._({
    required this.kind,
    required this.statusCode,
    required this.code,
    required this.message,
    required this.timestamp,
    required this.path,
    required this.details,
  });

  factory ApiFailure.fromDio(DioException exception) {
    final attachedFailure = exception.error;
    if (attachedFailure is ApiFailure) {
      return attachedFailure;
    }

    if (exception.type == DioExceptionType.badResponse) {
      final backendFailure = _fromBackendEnvelope(exception.response?.data);
      return backendFailure ?? ApiFailure.malformedResponse();
    }

    switch (exception.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return ApiFailure.timeout();
      case DioExceptionType.connectionError:
      case DioExceptionType.badCertificate:
        return ApiFailure.network();
      case DioExceptionType.cancel:
        return ApiFailure.cancelled();
      case DioExceptionType.unknown:
        return ApiFailure.unknown();
      case DioExceptionType.badResponse:
        // Handled before the switch so malformed response bodies have a
        // predictable local failure rather than a partially trusted one.
        return ApiFailure.malformedResponse();
    }
  }

  factory ApiFailure.local({
    required ApiFailureKind kind,
    required String code,
    required String message,
  }) {
    if (kind == ApiFailureKind.backend) {
      throw ArgumentError.value(
        kind,
        'kind',
        'Backend failures must come from a canonical response envelope.',
      );
    }

    return ApiFailure._(
      kind: kind,
      statusCode: null,
      code: code,
      message: message,
      timestamp: null,
      path: null,
      details: null,
    );
  }

  factory ApiFailure.network() => ApiFailure.local(
    kind: ApiFailureKind.network,
    code: 'NETWORK_ERROR',
    message: 'Unable to connect. Please check your connection.',
  );

  factory ApiFailure.timeout() => ApiFailure.local(
    kind: ApiFailureKind.timeout,
    code: 'REQUEST_TIMEOUT',
    message: 'The request timed out. Please try again.',
  );

  factory ApiFailure.cancelled() => ApiFailure.local(
    kind: ApiFailureKind.cancelled,
    code: 'REQUEST_CANCELLED',
    message: 'The request was cancelled.',
  );

  factory ApiFailure.malformedResponse() => ApiFailure.local(
    kind: ApiFailureKind.malformed,
    code: 'MALFORMED_RESPONSE',
    message: 'The server returned an invalid error response.',
  );

  factory ApiFailure.unknown() => ApiFailure.local(
    kind: ApiFailureKind.malformed,
    code: 'UNKNOWN_ERROR',
    message: 'An unexpected error occurred. Please try again.',
  );

  /// The message may come from a trusted canonical backend envelope or from
  /// one of this class's local constants. It never derives from `toString()`.
  String get displayMessage => message;

  /// Form-level validation messages are explicitly supplied by the backend.
  List<String> get validationMessages {
    final messages = details?['messages'];
    if (messages is! List) {
      return const [];
    }

    return List.unmodifiable(messages.whereType<String>());
  }

  /// Only the documented `field` and `message` strings are safe to surface
  /// inline. In particular, incoming `value` properties are never projected.
  Map<String, List<String>> get fieldErrors {
    final errors = details?['errors'];
    if (errors is! List) {
      return const {};
    }

    final fields = <String, List<String>>{};
    for (final error in errors) {
      if (error is! Map) {
        continue;
      }
      final field = error['field'];
      final fieldMessage = error['message'];
      if (field is! String || fieldMessage is! String) {
        continue;
      }
      fields.putIfAbsent(field, () => []).add(fieldMessage);
    }

    return UnmodifiableMapView({
      for (final entry in fields.entries)
        entry.key: List<String>.unmodifiable(entry.value),
    });
  }

  static ApiFailure? _fromBackendEnvelope(Object? data) {
    if (data is! Map) {
      return null;
    }

    final statusCode = data['statusCode'];
    final code = data['code'];
    final message = data['message'];
    final timestamp = data['timestamp'];
    final path = data['path'];
    final details = data['details'];

    if (statusCode is! int ||
        code is! String ||
        code.isEmpty ||
        message is! String ||
        message.isEmpty ||
        timestamp is! String ||
        timestamp.isEmpty ||
        path is! String ||
        path.isEmpty) {
      return null;
    }

    final parsedTimestamp = DateTime.tryParse(timestamp);
    if (parsedTimestamp == null || (details != null && details is! Map)) {
      return null;
    }

    return ApiFailure._(
      kind: ApiFailureKind.backend,
      statusCode: statusCode,
      code: code,
      message: message,
      timestamp: parsedTimestamp,
      path: path,
      details: details is Map ? _freezeDetails(details) : null,
    );
  }

  static Map<String, dynamic> _freezeDetails(Map source) {
    return UnmodifiableMapView({
      for (final entry in source.entries)
        if (entry.key is String)
          entry.key as String: entry.key == 'errors' && entry.value is List
              ? List<dynamic>.unmodifiable(
                  (entry.value as List).map(_freezeValidationError),
                )
              : _freezeValue(entry.value),
    });
  }

  static dynamic _freezeValidationError(dynamic value) {
    if (value is Map) {
      return _freezeMap(value, stripValueKeys: true);
    }
    return _freezeValue(value);
  }

  static Map<String, dynamic> _freezeMap(
    Map source, {
    bool stripValueKeys = false,
  }) {
    return UnmodifiableMapView({
      for (final entry in source.entries)
        if (entry.key is String && (!stripValueKeys || entry.key != 'value'))
          entry.key as String: _freezeValue(
            entry.value,
            stripValueKeys: stripValueKeys,
          ),
    });
  }

  static dynamic _freezeValue(dynamic value, {bool stripValueKeys = false}) {
    if (value is Map) {
      return _freezeMap(value, stripValueKeys: stripValueKeys);
    }
    if (value is List) {
      return List<dynamic>.unmodifiable(
        value.map((item) => _freezeValue(item, stripValueKeys: stripValueKeys)),
      );
    }
    return value;
  }
}
