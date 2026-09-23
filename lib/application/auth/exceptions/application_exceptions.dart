import '../../../infrastructure/core/network/api_failure.dart';

/// Base class for application exceptions
abstract class ApplicationException implements Exception {
  final ApiFailure failure;

  const ApplicationException(this.failure);

  String get message => failure.displayMessage;
  String get code => failure.code;
}

/// Thrown when a network error occurs
class NetworkException extends ApplicationException {
  final int? statusCode;

  NetworkException(String message, {this.statusCode, String? code})
    : super(
        ApiFailure.local(
          kind: ApiFailureKind.network,
          code: code ?? 'NETWORK_ERROR',
          message: message,
        ),
      );
}

/// Thrown when the server returns an error
class ServerException extends ApplicationException {
  final int statusCode;

  ServerException(String message, {required this.statusCode, String? code})
    : super(
        ApiFailure.local(
          kind: ApiFailureKind.malformed,
          code: code ?? 'SERVER_ERROR',
          message: message,
        ),
      );
}

/// Thrown when authentication fails
class AuthenticationException extends ApplicationException {
  AuthenticationException(String message, {String? code})
    : super(
        ApiFailure.local(
          kind: ApiFailureKind.malformed,
          code: code ?? 'AUTHENTICATION_ERROR',
          message: message,
        ),
      );
}

/// Thrown when authorization fails (not enough permissions)
class AuthorizationException extends ApplicationException {
  AuthorizationException(String message, {String? code})
    : super(
        ApiFailure.local(
          kind: ApiFailureKind.malformed,
          code: code ?? 'AUTHORIZATION_ERROR',
          message: message,
        ),
      );
}

/// Thrown when a session expires
class SessionExpiredException extends ApplicationException {
  SessionExpiredException()
    : super(
        ApiFailure.local(
          kind: ApiFailureKind.malformed,
          code: 'SESSION_EXPIRED',
          message: 'Session expired. Please login again.',
        ),
      );
}

/// Thrown when validation fails
class ValidationException extends ApplicationException {
  final Map<String, List<String>> errors;

  ValidationException(String message, {required this.errors, String? code})
    : super(
        ApiFailure.local(
          kind: ApiFailureKind.malformed,
          code: code ?? 'VALIDATION_ERROR',
          message: message,
        ),
      );
}

/// Thrown when a resource is not found
class NotFoundException extends ApplicationException {
  NotFoundException(String message, {String? code})
    : super(
        ApiFailure.local(
          kind: ApiFailureKind.malformed,
          code: code ?? 'NOT_FOUND',
          message: message,
        ),
      );
}

/// Thrown when there's a conflict (e.g., email already exists)
class ConflictException extends ApplicationException {
  ConflictException(String message, {String? code})
    : super(
        ApiFailure.local(
          kind: ApiFailureKind.malformed,
          code: code ?? 'CONFLICT',
          message: message,
        ),
      );
}

/// Thrown when rate limit is exceeded
class RateLimitException extends ApplicationException {
  final Duration? retryAfter;

  RateLimitException({this.retryAfter})
    : super(
        ApiFailure.local(
          kind: ApiFailureKind.malformed,
          code: 'RATE_LIMITED',
          message: retryAfter != null
              ? 'Too many requests. Try again in ${retryAfter.inSeconds} seconds.'
              : 'Too many requests. Please try again later.',
        ),
      );
}

/// Thrown when storage operations fail
class StorageException extends ApplicationException {
  StorageException(String message, {String? code})
    : super(
        ApiFailure.local(
          kind: ApiFailureKind.malformed,
          code: code ?? 'STORAGE_ERROR',
          message: message,
        ),
      );
}
