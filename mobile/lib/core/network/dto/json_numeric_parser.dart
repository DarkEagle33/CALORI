/// Safe, backward-compatible numeric JSON parsers for FastAPI / Pydantic v2
/// responses where `Decimal` fields are serialized as JSON strings (e.g.
/// `"175.00"`, `"97.00"`) while `float`/`int` fields or legacy/mock payloads
/// may be serialized as JSON `num` (`175.0`, `97`).
library;

/// Parses [value] into a nullable [double], accepting `num`, numeric `String`
/// (including Pydantic `Decimal` strings), or `null`.
double? parseNullableDouble(Object? value) {
  if (value == null) {
    return null;
  }
  if (value is num) {
    return value.toDouble();
  }
  if (value is String) {
    final normalized = value.trim();
    if (normalized.isEmpty) {
      return null;
    }
    return double.tryParse(normalized);
  }
  return null;
}

/// Parses [value] into a non-null [double], accepting `num` or numeric `String`.
///
/// If [fallback] is provided, returns [fallback] when [value] is `null` or
/// cannot be parsed; otherwise throws a [FormatException].
double parseRequiredDouble(
  Object? value, {
  String fieldName = 'numeric',
  double? fallback,
}) {
  final parsed = parseNullableDouble(value);
  if (parsed != null) {
    return parsed;
  }
  if (fallback != null) {
    return fallback;
  }
  throw FormatException(
    'Expected a number or Decimal string for "$fieldName", but received: $value (${value.runtimeType})',
  );
}

/// Parses [value] into a nullable [int], accepting `int`, `num`, numeric
/// `String` (including integer or decimal strings), or `null`.
int? parseNullableInt(Object? value) {
  if (value == null) {
    return null;
  }
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  if (value is String) {
    final normalized = value.trim();
    if (normalized.isEmpty) {
      return null;
    }
    return int.tryParse(normalized) ?? double.tryParse(normalized)?.toInt();
  }
  return null;
}

/// Parses [value] into a non-null [int], accepting `int`, `num`, or numeric
/// `String`.
///
/// If [fallback] is provided, returns [fallback] when [value] is `null` or
/// cannot be parsed; otherwise throws a [FormatException].
int parseRequiredInt(
  Object? value, {
  String fieldName = 'integer',
  int? fallback,
}) {
  final parsed = parseNullableInt(value);
  if (parsed != null) {
    return parsed;
  }
  if (fallback != null) {
    return fallback;
  }
  throw FormatException(
    'Expected an integer or numeric string for "$fieldName", but received: $value (${value.runtimeType})',
  );
}
