import 'package:flutter/foundation.dart';

/// Base class for all network and API exceptions in CALORI.
abstract class CaloriApiException implements Exception {
  const CaloriApiException(this.message, {this.cause});

  final String message;
  final Object? cause;

  @override
  String toString() => '$runtimeType: $message';
}

/// Thrown when authentication credentials or token resolution fails locally.
class CaloriAuthenticationException extends CaloriApiException {
  const CaloriAuthenticationException(
    super.message, {
    super.cause,
    this.uri,
  });

  final Uri? uri;

  @override
  String toString() => 'CaloriAuthenticationException: $message (uri: $uri)';
}

/// Thrown when environment configuration is missing, malformed, or violates security policy.
class CaloriEnvironmentConfigurationException extends CaloriApiException {
  const CaloriEnvironmentConfigurationException(super.message, {super.cause});

  @override
  String toString() => 'CaloriEnvironmentConfigurationException: $message';
}

/// Thrown when a network transport failure occurs (e.g. offline, DNS resolution failure, connection refused).
class CaloriNetworkException extends CaloriApiException {
  const CaloriNetworkException(
    super.message, {
    super.cause,
    this.uri,
  });

  final Uri? uri;

  @override
  String toString() => 'CaloriNetworkException: $message (uri: $uri)';
}

/// Thrown when an HTTP connection or read times out.
class CaloriTimeoutException extends CaloriApiException {
  const CaloriTimeoutException(
    super.message, {
    super.cause,
    this.uri,
    this.duration,
  });

  final Uri? uri;
  final Duration? duration;

  @override
  String toString() =>
      'CaloriTimeoutException: $message (uri: $uri, duration: ${duration?.inSeconds}s)';
}

/// Base exception for non-2xx HTTP responses returned by the CALORI API.
class CaloriHttpException extends CaloriApiException {
  const CaloriHttpException({
    required this.statusCode,
    required String message,
    this.errorCode,
    this.details,
    this.uri,
    this.method,
    Object? cause,
  }) : super(message, cause: cause);

  final int statusCode;
  final String? errorCode;
  final dynamic details;
  final Uri? uri;
  final String? method;

  @override
  String toString() =>
      'CaloriHttpException($statusCode): $message (method: $method, uri: $uri, errorCode: $errorCode)';

  /// Creates a specific [CaloriHttpException] subclass according to the HTTP [statusCode].
  factory CaloriHttpException.fromResponse({
    required int statusCode,
    required dynamic body,
    Uri? uri,
    String? method,
  }) {
    String extractedMessage = 'HTTP $statusCode error';
    String? extractedCode;
    dynamic extractedDetails;

    if (body is Map<String, dynamic>) {
      // Pydantic / FastAPI error response format
      final detail = body['detail'];
      if (detail is String) {
        extractedMessage = detail;
      } else if (detail is List) {
        extractedMessage = 'Request validation failed with ${detail.length} errors';
        extractedDetails = detail;
      } else if (detail != null) {
        extractedMessage = detail.toString();
        extractedDetails = detail;
      } else if (body['message'] is String) {
        extractedMessage = body['message'] as String;
      }

      if (body['code'] is String) {
        extractedCode = body['code'] as String;
      } else if (body['error_code'] is String) {
        extractedCode = body['error_code'] as String;
      }
    } else if (body is String && body.trim().isNotEmpty) {
      extractedMessage = body;
    }

    switch (statusCode) {
      case 400:
        return CaloriBadRequestException(
          statusCode: statusCode,
          message: extractedMessage,
          errorCode: extractedCode,
          details: extractedDetails,
          uri: uri,
          method: method,
        );
      case 401:
        return CaloriUnauthorizedException(
          statusCode: statusCode,
          message: extractedMessage,
          errorCode: extractedCode,
          details: extractedDetails,
          uri: uri,
          method: method,
        );
      case 403:
        return CaloriForbiddenException(
          statusCode: statusCode,
          message: extractedMessage,
          errorCode: extractedCode,
          details: extractedDetails,
          uri: uri,
          method: method,
        );
      case 404:
        return CaloriNotFoundException(
          statusCode: statusCode,
          message: extractedMessage,
          errorCode: extractedCode,
          details: extractedDetails,
          uri: uri,
          method: method,
        );
      case 409:
        return CaloriConflictException(
          statusCode: statusCode,
          message: extractedMessage,
          errorCode: extractedCode,
          details: extractedDetails,
          uri: uri,
          method: method,
        );
      case 422:
        return CaloriValidationException(
          statusCode: statusCode,
          message: extractedMessage,
          errorCode: extractedCode,
          details: extractedDetails,
          uri: uri,
          method: method,
        );
      case 429:
        return CaloriRateLimitException(
          statusCode: statusCode,
          message: extractedMessage,
          errorCode: extractedCode,
          details: extractedDetails,
          uri: uri,
          method: method,
        );
      default:
        if (statusCode >= 500) {
          return CaloriServerException(
            statusCode: statusCode,
            message: extractedMessage,
            errorCode: extractedCode,
            details: extractedDetails,
            uri: uri,
            method: method,
          );
        }
        return CaloriHttpException(
          statusCode: statusCode,
          message: extractedMessage,
          errorCode: extractedCode,
          details: extractedDetails,
          uri: uri,
          method: method,
        );
    }
  }
}

/// HTTP 400 Bad Request
class CaloriBadRequestException extends CaloriHttpException {
  const CaloriBadRequestException({
    required super.statusCode,
    required super.message,
    super.errorCode,
    super.details,
    super.uri,
    super.method,
    super.cause,
  });
}

/// HTTP 401 Unauthorized (invalid or expired token)
class CaloriUnauthorizedException extends CaloriHttpException {
  const CaloriUnauthorizedException({
    required super.statusCode,
    required super.message,
    super.errorCode,
    super.details,
    super.uri,
    super.method,
    super.cause,
  });
}

/// HTTP 403 Forbidden (authenticated user lacks access)
class CaloriForbiddenException extends CaloriHttpException {
  const CaloriForbiddenException({
    required super.statusCode,
    required super.message,
    super.errorCode,
    super.details,
    super.uri,
    super.method,
    super.cause,
  });
}

/// HTTP 404 Not Found
class CaloriNotFoundException extends CaloriHttpException {
  const CaloriNotFoundException({
    required super.statusCode,
    required super.message,
    super.errorCode,
    super.details,
    super.uri,
    super.method,
    super.cause,
  });
}

/// HTTP 409 Conflict (e.g. concurrent state modification, duplicate unique constraint)
class CaloriConflictException extends CaloriHttpException {
  const CaloriConflictException({
    required super.statusCode,
    required super.message,
    super.errorCode,
    super.details,
    super.uri,
    super.method,
    super.cause,
  });
}

/// Represents an individual field validation error returned by FastAPI / Pydantic.
@immutable
class PydanticValidationError {
  const PydanticValidationError({
    required this.location,
    required this.message,
    this.type,
    this.input,
  });

  /// Path segments identifying the failing parameter or field (e.g. `['body', 'weight_kg']`).
  final List<String> location;

  /// Human-readable validation error message.
  final String message;

  /// Pydantic error code / type string (e.g. `greater_than`, `missing`).
  final String? type;

  /// The input value that triggered the validation error.
  final dynamic input;

  /// Convenience getter for the target field name (last segment in [location]).
  String get field => location.isNotEmpty ? location.last : '';

  factory PydanticValidationError.fromJson(Map<String, dynamic> json) {
    final rawLoc = json['loc'];
    final locList = <String>[];
    if (rawLoc is List) {
      for (final item in rawLoc) {
        locList.add(item.toString());
      }
    }
    return PydanticValidationError(
      location: locList,
      message: (json['msg'] as String?) ?? 'Invalid value',
      type: json['type'] as String?,
      input: json['input'],
    );
  }

  @override
  String toString() => '${location.join('.')}: $message';
}

/// HTTP 422 Unprocessable Entity (FastAPI / Pydantic Schema Validation Failure)
class CaloriValidationException extends CaloriHttpException {
  CaloriValidationException({
    required super.statusCode,
    required super.message,
    super.errorCode,
    super.details,
    super.uri,
    super.method,
    super.cause,
  }) : errors = _parseErrors(details);

  final List<PydanticValidationError> errors;

  static List<PydanticValidationError> _parseErrors(dynamic rawDetails) {
    if (rawDetails is List) {
      final list = <PydanticValidationError>[];
      for (final item in rawDetails) {
        if (item is Map<String, dynamic>) {
          list.add(PydanticValidationError.fromJson(item));
        }
      }
      return List.unmodifiable(list);
    }
    return const [];
  }

  /// Convenience getter to find validation error for a specific field name.
  String? firstErrorForField(String fieldName) {
    for (final err in errors) {
      if (err.location.contains(fieldName)) {
        return err.message;
      }
    }
    return null;
  }
}

/// Alias for [CaloriValidationException] matching HTTP status name.
typedef CaloriUnprocessableEntityException = CaloriValidationException;

/// HTTP 429 Too Many Requests
class CaloriRateLimitException extends CaloriHttpException {
  const CaloriRateLimitException({
    required super.statusCode,
    required super.message,
    super.errorCode,
    super.details,
    super.uri,
    super.method,
    super.cause,
  });
}

/// HTTP 500+ Internal Server Error
class CaloriServerException extends CaloriHttpException {
  const CaloriServerException({
    required super.statusCode,
    required super.message,
    super.errorCode,
    super.details,
    super.uri,
    super.method,
    super.cause,
  });
}
