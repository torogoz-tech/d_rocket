import 'package:d_rocket/d_rocket.dart';

/// Exceptions raised by the d_rest runtime (now
/// absorbed into d_rocket as part of the roadmap).
///
/// Three flavors:
/// - [RestHttpException]: the server responded with a
///   non-success status code.
/// - [NetworkException]: the connection failed (DNS,
///   socket, timeout, etc.).
/// - [RestConfigException]: the configuration or the
///   annotations are invalid.
sealed class RestException implements Exception {
  const RestException(this.message);
  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

/// The server responded with an error status code.
class RestHttpException extends RestException {
  RestHttpException({
    required this.statusCode,
    required this.request,
    this.reasonPhrase,
    this.rawBody = '',
    this.errorBody,
    this.responseHeaders = const <String, String>{},
  }) : super('HTTP $statusCode${reasonPhrase != null ? ' $reasonPhrase' : ''}');

  final int statusCode;
  final String? reasonPhrase;
  final String rawBody;
  final Object? errorBody;
  final Map<String, String> responseHeaders;
  final RestRequest request;

  /// For `application/problem+json` (RFC 9457, formerly RFC 7807), if the
  /// server sent it.
  Map<String, dynamic>? get problemDetails {
    final Object? body = errorBody;
    if (body is Map<String, dynamic>) return body;
    return null;
  }

  /// Typed RFC 9457 view, including field validation messages when present.
  RestProblemDetails get problem {
    final List<RestProblemDetails> values = problems;
    return values.isEmpty ? const RestProblemDetails() : values.first;
  }

  /// All RFC 9457 problem objects in the response body.
  ///
  /// A normal object produces one item. An array of objects is preserved as
  /// multiple items for APIs that return more than one problem.
  List<RestProblemDetails> get problems =>
      RestProblemDetails.listFromJson(errorBody);

  /// Explains why [errorBody] could not be interpreted as problem details.
  ///
  /// This is deliberately diagnostic-only: it never replaces [rawBody] or
  /// the existing [problemDetails] compatibility getter.
  String? get problemDiagnostic {
    if (errorBody == null || errorBody is Map) return null;
    if (errorBody is List) {
      final List<Object?> values = errorBody! as List<Object?>;
      if (values.every((Object? value) => value is Map)) return null;
      return 'RFC 9457 problem array contains a non-object item';
    }
    return 'RFC 9457 problem details must be a JSON object or array of objects';
  }

  /// The parsed `Retry-After` date, when the response uses an HTTP-date.
  DateTime? get retryAfterDate => _retryAfter?.date;

  /// Returns the retry delay represented by `Retry-After`.
  ///
  /// Delta-seconds are returned directly. HTTP-dates are calculated relative
  /// to [now] and past dates result in a zero delay.
  Duration? retryAfterDelay({DateTime? now}) {
    final RestRetryAfter? value = _retryAfter;
    if (value == null) return null;
    if (value.delay != null) return value.delay;
    final DateTime? date = value.date;
    if (date == null) return null;
    final Duration delay = date.difference(now ?? DateTime.now().toUtc());
    return delay.isNegative ? Duration.zero : delay;
  }

  RestRetryAfter? get _retryAfter {
    for (final MapEntry<String, String> entry in responseHeaders.entries) {
      if (entry.key.toLowerCase() == 'retry-after') {
        return RestRetryAfter.parse(entry.value);
      }
    }
    return null;
  }

  /// Correlation id from response headers or the structured payload.
  String? get traceId =>
      _header('trace-id') ?? _header('x-trace-id') ?? problem.traceId;

  /// Request id from response headers or the structured payload.
  String? get requestId =>
      _header('request-id') ?? _header('x-request-id') ?? problem.requestId;

  String? _header(String name) {
    for (final MapEntry<String, String> entry in responseHeaders.entries) {
      if (entry.key.toLowerCase() == name) return entry.value;
    }
    return null;
  }
}

/// The connection failed (no response from the server).
class NetworkException extends RestException {
  NetworkException(super.message, {this.cause});
  final Object? cause;
}

/// Configuration error (missing annotation, empty baseUrl, etc.).
class RestConfigException extends RestException {
  RestConfigException(super.message);
}
