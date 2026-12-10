import 'package:d_rocket/d_rocket.dart';

import 'diagnostic_payload.dart';

/// HTTP wrapper that publishes one structured event per request.
class DiagnosticHttpClient implements HttpClient {
  const DiagnosticHttpClient(this.inner, {this.policy});

  final HttpClient inner;
  final DiagnosticPolicy? policy;

  @override
  Future<RestResponse<dynamic>> execute(
    RestRequest request, {
    required Decoder<dynamic> decoder,
    CancelToken? cancelToken,
  }) async {
    final DateTime started = DateTime.now();
    final DrocketDiagnostics diagnostics = DrocketDiagnostics.instance;
    final DiagnosticPolicy activePolicy =
        policy ?? diagnostics.diagnosticPolicy;
    try {
      final response = await inner.execute(
        request,
        decoder: decoder,
        cancelToken: cancelToken,
      );
      _record(request, started, response: response, policy: activePolicy);
      return response;
    } catch (error) {
      _record(request, started, error: error, policy: activePolicy);
      rethrow;
    }
  }

  @override
  Future<void> close() => inner.close();

  void _record(
    RestRequest request,
    DateTime started, {
    RestResponse<dynamic>? response,
    Object? error,
    required DiagnosticPolicy policy,
  }) {
    final diagnostics = DrocketDiagnostics.instance;
    DrocketDiagnostics.instance.record(
      DiagnosticEvent(
        category: DiagnosticCategory.rest,
        operation: request.method,
        startedAt: started,
        duration: DateTime.now().difference(started),
        success: error == null && response?.isSuccess == true,
        statusCode: response?.statusCode ??
            (error is RestHttpException ? error.statusCode : null),
        error: error?.toString(),
        metadata: <String, Object?>{
          'request': _requestPayload(request, diagnostics, policy),
          'response': response != null
              ? _responsePayload(response, diagnostics, policy)
              : _errorResponsePayload(error, diagnostics, policy),
        },
      ),
    );
  }

  Map<String, Object?> _requestPayload(
    RestRequest request,
    DrocketDiagnostics diagnostics,
    DiagnosticPolicy policy,
  ) {
    final String body = request.bodyAsString;
    final RestMultipartBody? multipart = request.body is RestMultipartBody
        ? request.body! as RestMultipartBody
        : null;
    final payload = _boundedPayload(
      policy.redactBodyText(body),
      diagnostics.maxPayloadLength,
    );
    return <String, Object?>{
      'method': request.method,
      'url': policy.redactUri(Uri.parse(request.fullUrl)).toString(),
      'headers': diagnostics.includeSensitiveData
          ? policy.redactHeaders(request.headers)
          : request.headers.keys.toList(growable: false),
      'body': multipart != null
          ? '<multipart>'
          : diagnostics.includeSensitiveData
              ? payload.value
              : '<hidden>',
      'bodyLength': multipart?.toBytes().length ?? body.length,
      if (multipart != null) 'multipart': _requestMultipartPayload(multipart),
      if (payload.truncated) 'bodyTruncated': true,
    };
  }

  Map<String, Object?> _responsePayload(
    RestResponse<dynamic>? response,
    DrocketDiagnostics diagnostics,
    DiagnosticPolicy policy,
  ) {
    if (response == null) return const <String, Object?>{};
    final RestMultipartResponse? multipart =
        response.body is RestMultipartResponse
            ? response.body! as RestMultipartResponse
            : null;
    final payload = _boundedPayload(
      policy.redactBodyText(response.rawBody),
      diagnostics.maxPayloadLength,
    );
    final String? retryAfter = _header(response.headers, 'retry-after');
    return <String, Object?>{
      'statusCode': response.statusCode,
      if (response.reasonPhrase != null) 'reasonPhrase': response.reasonPhrase,
      'headers': diagnostics.includeSensitiveData
          ? policy.redactHeaders(response.headers)
          : response.headers.keys.toList(growable: false),
      'body': multipart != null
          ? '<multipart>'
          : diagnostics.includeSensitiveData
              ? payload.value
              : '<hidden>',
      'bodyLength': multipart == null
          ? response.rawBody.length
          : multipart.parts.fold<int>(
              0,
              (int total, RestMultipartResponsePart part) =>
                  total + part.bytes.length,
            ),
      if (multipart != null) 'multipart': _responseMultipartPayload(multipart),
      if (retryAfter != null) 'retryAfter': retryAfter,
      'transfer': _responseTransferPayload(response, multipart),
      if (payload.truncated) 'bodyTruncated': true,
    };
  }

  Map<String, Object?> _requestMultipartPayload(RestMultipartBody body) {
    return <String, Object?>{
      'boundary': body.boundary,
      'partCount': body.parts.length,
      'parts': body.parts
          .map(
            (RestMultipartPart part) => <String, Object?>{
              'name': part.name,
              'filename': part.filename,
              'contentType': part.contentType,
              'byteLength': part.bytes.length,
            },
          )
          .toList(growable: false),
    };
  }

  Map<String, Object?> _responseMultipartPayload(
    RestMultipartResponse response,
  ) {
    return <String, Object?>{
      'boundary': response.boundary,
      'partCount': response.parts.length,
      'parts': response.parts
          .map(
            (RestMultipartResponsePart part) => <String, Object?>{
              'name': part.name,
              'filename': part.filename,
              'contentType': part.contentType,
              'byteLength': part.bytes.length,
              if (part.headers['content-range'] != null)
                'contentRange': part.headers['content-range'],
            },
          )
          .toList(growable: false),
    };
  }

  Map<String, Object?> _errorResponsePayload(
    Object? error,
    DrocketDiagnostics diagnostics,
    DiagnosticPolicy policy,
  ) {
    if (error is! RestHttpException) return const <String, Object?>{};
    final payload = _boundedPayload(
      policy.redactBodyText(error.rawBody),
      diagnostics.maxPayloadLength,
    );
    final RestProblemDetails problem = error.problem;
    final String? retryAfter = _header(error.responseHeaders, 'retry-after');
    final Duration? retryAfterDelay = error.retryAfterDelay();
    return <String, Object?>{
      'statusCode': error.statusCode,
      if (error.reasonPhrase != null) 'reasonPhrase': error.reasonPhrase,
      if (problem.code != null) 'code': problem.code,
      if (error.traceId != null) 'traceId': error.traceId,
      if (error.requestId != null) 'requestId': error.requestId,
      if (diagnostics.includeSensitiveData &&
          problem.validationErrors.isNotEmpty)
        'validationErrors': problem.validationErrors,
      'body': diagnostics.includeSensitiveData ? payload.value : '<hidden>',
      'bodyLength': error.rawBody.length,
      if (retryAfter != null) 'retryAfter': retryAfter,
      if (retryAfterDelay != null)
        'retryAfterDelayMs': retryAfterDelay.inMilliseconds,
      if (payload.truncated) 'bodyTruncated': true,
    };
  }

  Map<String, Object?> _responseTransferPayload(
    RestResponse<dynamic> response,
    RestMultipartResponse? multipart,
  ) {
    final int receivedBytes = multipart == null
        ? response.rawBody.length
        : multipart.parts.fold<int>(
            0,
            (int total, RestMultipartResponsePart part) =>
                total + part.bytes.length,
          );
    final int? totalBytes = int.tryParse(
      _header(response.headers, 'content-length') ?? '',
    );
    return <String, Object?>{
      'receivedBytes': receivedBytes,
      if (totalBytes != null) 'totalBytes': totalBytes,
      if (totalBytes != null && totalBytes > 0)
        'fraction': (receivedBytes / totalBytes).clamp(0.0, 1.0),
    };
  }

  DiagnosticPayload _boundedPayload(String value, int maxLength) {
    if (value.length <= maxLength) {
      return DiagnosticPayload(value: value, truncated: false);
    }
    return DiagnosticPayload(
      value: value.substring(0, maxLength),
      truncated: true,
    );
  }

  String? _header(Map<String, String> headers, String name) {
    for (final MapEntry<String, String> entry in headers.entries) {
      if (entry.key.toLowerCase() == name) return entry.value;
    }
    return null;
  }
}
