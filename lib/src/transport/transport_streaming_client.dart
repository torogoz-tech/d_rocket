import 'dart:async';

import 'package:http/http.dart' as http;

import '../rest/cancel_token.dart';
import '../rest/rest_transfer_progress.dart';

import 'transport_policy.dart';
import 'transport_request_context.dart';
import 'transport_response_context.dart';
import 'transport_response_decision.dart';

/// Applies a shared [TransportPolicy] to streaming HTTP downloads.
class TransportStreamingClient extends http.BaseClient {
  TransportStreamingClient({
    http.Client? httpClient,
    required this.policy,
    this.maxAttempts = 1,
    this.onProgress,
    this.cancelToken,
  })  : _httpClient = httpClient ?? http.Client(),
        _ownsHttpClient = httpClient == null,
        assert(maxAttempts > 0);

  final http.Client _httpClient;
  final TransportPolicy policy;
  final int maxAttempts;
  final bool _ownsHttpClient;
  final void Function(RestTransferProgress progress)? onProgress;
  final CancelToken? cancelToken;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    return _sendWithOptions(
      request,
      onProgress: onProgress,
      cancelToken: cancelToken,
    );
  }

  /// Starts a replayable GET download with optional progress, cancellation
  /// and HTTP range resumption.
  Future<http.StreamedResponse> download(
    Uri uri, {
    Map<String, String> headers = const <String, String>{},
    CancelToken? cancelToken,
    void Function(RestTransferProgress progress)? onProgress,
    int? resumeFrom,
    String? ifRange,
  }) {
    if (resumeFrom != null && resumeFrom < 0) {
      throw ArgumentError.value(
          resumeFrom, 'resumeFrom', 'must not be negative');
    }
    final http.Request request = http.Request('GET', uri)
      ..headers.addAll(headers);
    if (resumeFrom != null && resumeFrom > 0) {
      request.headers['Range'] = 'bytes=$resumeFrom-';
    }
    if (ifRange != null) request.headers['If-Range'] = ifRange;
    return _sendWithOptions(
      request,
      onProgress: onProgress,
      cancelToken: cancelToken,
      initialReceivedBytes: resumeFrom ?? 0,
    );
  }

  Future<http.StreamedResponse> _sendWithOptions(
    http.BaseRequest request, {
    required void Function(RestTransferProgress progress)? onProgress,
    required CancelToken? cancelToken,
    int initialReceivedBytes = 0,
  }) async {
    http.BaseRequest current = request;
    for (int attempt = 1; attempt <= maxAttempts; attempt++) {
      if (cancelToken?.isCancelled == true) {
        throw RequestCancelledException(cancelToken!.reason ?? 'cancelled');
      }
      TransportRequestContext prepared = await policy.prepareRequest(
        TransportRequestContext(
          method: current.method,
          uri: current.url,
          headers: current.headers,
          body: current is http.Request ? current.bodyBytes : null,
          attempt: attempt,
        ),
      );
      late http.StreamedResponse response;
      for (int redirect = 0; redirect <= 5; redirect++) {
        current = _copyRequest(current, prepared);
        response = await _httpClient.send(current);
        final String? location = response.headers['location'];
        if (location == null || !_isRedirect(response.statusCode)) break;
        if (redirect == 5) {
          await response.stream.drain<void>();
          throw StateError('Streaming transport exceeded redirect limit');
        }
        await response.stream.drain<void>();
        final TransportRequestContext redirected = prepared.forRedirect(
          prepared.uri.resolve(location),
        );
        prepared = await policy.prepareRequest(redirected);
      }
      final TransportResponseDecision decision = await policy.processResponse(
        TransportResponseContext(
          method: current.method,
          uri: current.url,
          statusCode: response.statusCode,
          headers: response.headers,
          attempt: attempt,
        ),
      );
      if (!decision.retry || attempt == maxAttempts) {
        return _withProgress(
          response,
          onProgress: onProgress,
          cancelToken: cancelToken,
          initialReceivedBytes: initialReceivedBytes,
        );
      }
      await response.stream.drain<void>();
      if (decision.delay > Duration.zero) {
        await Future.any<void>(<Future<void>>[
          Future<void>.delayed(decision.delay),
          if (cancelToken != null)
            cancelToken.whenCancelled.then<void>(
              (String reason) => throw RequestCancelledException(reason),
            ),
        ]);
      }
    }
    throw StateError('Transport policy exhausted without a response');
  }

  http.StreamedResponse _withProgress(
    http.StreamedResponse response, {
    required void Function(RestTransferProgress progress)? onProgress,
    required CancelToken? cancelToken,
    required int initialReceivedBytes,
  }) {
    if (onProgress == null && cancelToken == null) return response;

    final int initial = response.statusCode == 206 ? initialReceivedBytes : 0;
    final int? total = _totalBytes(response, initial);
    final StreamController<List<int>> controller =
        StreamController<List<int>>();
    StreamSubscription<List<int>>? subscription;
    bool completed = false;
    int received = initial;

    Future<void> cancelStream(String reason) async {
      if (completed) return;
      completed = true;
      await subscription?.cancel();
      if (!controller.isClosed) {
        controller.addError(RequestCancelledException(reason));
        await controller.close();
      }
    }

    controller.onListen = () {
      onProgress?.call(
        RestTransferProgress(
          receivedBytes: received,
          totalReceivedBytes: total,
        ),
      );
      subscription = response.stream.listen(
        (List<int> chunk) {
          received += chunk.length;
          onProgress?.call(
            RestTransferProgress(
              receivedBytes: received,
              totalReceivedBytes: total,
            ),
          );
          controller.add(chunk);
        },
        onError: (Object error, StackTrace stackTrace) {
          if (completed) return;
          controller.addError(error, stackTrace);
        },
        onDone: () {
          if (completed) return;
          completed = true;
          controller.close();
        },
      );
      if (cancelToken != null) {
        unawaited(
          cancelToken.whenCancelled.then<void>(cancelStream),
        );
      }
    };
    controller.onCancel = () => subscription?.cancel();

    return http.StreamedResponse(
      controller.stream,
      response.statusCode,
      contentLength: response.contentLength,
      request: response.request,
      headers: response.headers,
      isRedirect: response.isRedirect,
      persistentConnection: response.persistentConnection,
      reasonPhrase: response.reasonPhrase,
    );
  }

  @override
  void close() {
    if (_ownsHttpClient) _httpClient.close();
  }

  http.BaseRequest _copyRequest(
    http.BaseRequest original,
    TransportRequestContext context,
  ) {
    if (original is! http.Request) {
      if (context.uri != original.url ||
          context.headers.length != original.headers.length) {
        throw StateError(
          'Streaming retries require an http.Request with a replayable body',
        );
      }
      return original;
    }
    return http.Request(original.method, context.uri)
      // Redirects are followed here so cross-origin credentials can be
      // removed through TransportRequestContext.forRedirect first.
      ..followRedirects = false
      ..maxRedirects = original.maxRedirects
      ..persistentConnection = original.persistentConnection
      ..headers.addAll(context.headers)
      ..bodyBytes = original.bodyBytes;
  }

  bool _isRedirect(int statusCode) =>
      statusCode == 301 ||
      statusCode == 302 ||
      statusCode == 303 ||
      statusCode == 307 ||
      statusCode == 308;
}

int? _totalBytes(http.StreamedResponse response, int initialReceivedBytes) {
  final String? range = response.headers['content-range'];
  final RegExpMatch? rangeMatch = range == null
      ? null
      : RegExp(r'^bytes\s+\d+-\d+/(\d+|\*)$', caseSensitive: false)
          .firstMatch(range);
  final String? rangeTotal = rangeMatch?.group(1);
  if (rangeTotal != null && rangeTotal != '*') {
    return int.tryParse(rangeTotal);
  }
  final int? contentLength = response.contentLength;
  if (contentLength == null || contentLength < 0) return null;
  return contentLength + initialReceivedBytes;
}
