import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:d_rocket/d_rocket.dart';

/// Default [HttpClient] implementation backed by `package:http`.
class HttpPackageClient implements HttpClient {
  final http.Client _http;
  final List<RestInterceptor> interceptors;
  final bool _ownsHttp;
  final int maxMultipartParts;
  final int? maxMultipartBytes;

  HttpPackageClient({
    http.Client? client,
    List<RestInterceptor> interceptors = const <RestInterceptor>[],
    this.maxMultipartParts = 100,
    this.maxMultipartBytes,
    CookieJar? cookieJar,
  })  : _http = client ?? http.Client(),
        _ownsHttp = client == null,
        interceptors = List<RestInterceptor>.unmodifiable(<RestInterceptor>[
          ...interceptors,
          if (cookieJar != null) CookieJarInterceptor(cookieJar),
        ]);

  @override
  Future<RestResponse<dynamic>> execute(
    RestRequest request, {
    required Decoder<dynamic> decoder,
    CancelToken? cancelToken,
  }) async {
    final CompositeInterceptor chain = CompositeInterceptor(interceptors);
    final RestRequest req = await chain.onRequest(request);

    final Uri uri = Uri.parse(req.fullUrl);
    final http.BaseRequest httpReq;
    final RestStreamingBody? streamingBody =
        req.body is RestStreamingBody ? req.body! as RestStreamingBody : null;
    if (streamingBody != null) {
      final http.StreamedRequest streamedRequest =
          http.StreamedRequest(req.method, uri);
      if (streamingBody.totalBytes != null) {
        streamedRequest.contentLength = streamingBody.totalBytes!;
      }
      httpReq = streamedRequest;
      if (streamingBody.contentType != null) {
        streamedRequest.headers['Content-Type'] = streamingBody.contentType!;
      }
      unawaited(
        _writeStreamingBody(
          streamingBody,
          streamedRequest,
          cancelToken: cancelToken ?? request.cancelToken,
          onProgress: req.onProgress,
        ),
      );
    } else {
      httpReq = http.Request(req.method, uri);
    }
    httpReq.headers.addAll(req.headers);

    if (req.body != null && streamingBody == null) {
      final Object body = req.body!;
      final http.Request regularRequest = httpReq as http.Request;
      if (body is String) {
        regularRequest.body = body;
        final int bodyLength = utf8.encode(body).length;
        _reportRequestProgress(req.onProgress, bodyLength, bodyLength);
      } else if (body is List<int>) {
        regularRequest.bodyBytes = body;
        _reportRequestProgress(req.onProgress, body.length, body.length);
      } else {
        // Refuse to silently fall back to `body.toString`: the
        // caller almost certainly meant a `String` or `List<int>` body
        // (the two types `package:http` accepts). Anything else is
        // either a misconfiguration or a forgotten `@RawBody` and we
        // want to surface that loudly.
        throw RestConfigException(
          'Unsupported body type for RestRequest: ${body.runtimeType}. '
          'Use String, List<int>, or annotate the parameter with '
          '`@RawBody()` to bypass serialisation.',
        );
      }
    }

    //: the caller can pass a [CancelToken]
    // via `request.cancelToken` (or the named
    // `cancelToken:` argument). If the token is
    // already cancelled when we enter, we abort
    // before even sending the request (saves a
    // round-trip + a doomed 200 from the server).
    final CancelToken? token = cancelToken ?? request.cancelToken;
    if (token?.isCancelled ?? false) {
      throw RequestCancelledException(token!.reason ?? 'cancelled');
    }
    final Completer<void> cancelCompleter = Completer<void>();
    final void Function()? removeCancelListener =
        token?.onCancel((String reason) {
      if (!cancelCompleter.isCompleted) {
        cancelCompleter.complete();
      }
    });

    try {
      final http.StreamedResponse streamed = await _sendRequest(
        httpReq,
        token: token,
        timeout: req.timeout ?? const Duration(seconds: 30),
      );
      if (token?.isCancelled ?? false) {
        throw RequestCancelledException(token!.reason ?? 'cancelled');
      }

      //: race the body stream against the
      // cancel completer. If the user cancels
      // mid-stream, we stop reading the body
      // (freeing the socket) and throw.
      final List<int> rawBytes = await _readResponseBody(
        streamed.stream,
        cancelFuture: cancelCompleter.future,
        cancelReason: () => token?.reason ?? 'cancelled',
        onProgress: req.onProgress,
        totalBytes: streamed.contentLength,
      );
      final String raw = utf8.decode(rawBytes, allowMalformed: true);

      final Map<String, String> responseHeaders = <String, String>{};
      streamed.headers.forEach((String name, String value) {
        responseHeaders[name] = value;
      });

      // Decode the body as JSON first when the content type indicates JSON.
      final dynamic decoded = _tryDecode(raw, responseHeaders, rawBytes);

      final RestResponse<dynamic> response = RestResponse<dynamic>(
        statusCode: streamed.statusCode,
        reasonPhrase: streamed.reasonPhrase,
        headers: responseHeaders,
        body: decoded,
        rawBody: raw,
        request: req,
      );

      if (response.isSuccess) {
        final RestResponse<dynamic> processed =
            await chain.onResponse(response);
        return processed;
      }

      final RestException error = RestHttpException(
        statusCode: streamed.statusCode,
        request: req,
        reasonPhrase: streamed.reasonPhrase,
        rawBody: raw,
        errorBody: decoded,
        responseHeaders: responseHeaders,
      );
      throw await chain.onError(error);
    } on TimeoutException catch (e) {
      throw NetworkException('Request timed out: ${req.fullUrl}', cause: e);
    } on http.ClientException catch (e) {
      //: when we abort the socket, package:http
      // raises a ClientException. Surface it as a
      // RequestCancelledException so the user can
      // `onError: (e) => e is RequestCancelledException`.
      if (token?.isCancelled ?? false) {
        throw RequestCancelledException(token?.reason ?? 'cancelled');
      }
      throw NetworkException('Network error: ${e.message}', cause: e);
    } on RestMultipartException {
      rethrow;
    } on RestException {
      rethrow;
    } on RequestCancelledException {
      rethrow;
    } catch (e) {
      if (token?.isCancelled ?? false) {
        throw RequestCancelledException(token?.reason ?? 'cancelled');
      }
      throw NetworkException('Unexpected error: $e', cause: e);
    } finally {
      removeCancelListener?.call();
    }
  }

  Future<void> _writeStreamingBody(
    RestStreamingBody body,
    http.StreamedRequest request, {
    CancelToken? cancelToken,
    RestTransferProgressCallback? onProgress,
  }) async {
    StreamSubscription<List<int>>? subscription;
    bool stopped = false;
    int sent = 0;
    Future<void> stop(String reason) async {
      if (stopped) return;
      stopped = true;
      await subscription?.cancel();
      await request.sink.close();
    }

    void Function()? removeCancelListener;
    try {
      subscription = body.chunks.listen(
        (List<int> chunk) {
          sent += chunk.length;
          onProgress?.call(
            RestTransferProgress(
              sentBytes: sent,
              totalSentBytes: body.totalBytes,
            ),
          );
          request.sink.add(chunk);
        },
        onError: (Object error, StackTrace stackTrace) {
          if (!stopped) request.sink.addError(error, stackTrace);
        },
      );
      final Future<void> bodyDone = subscription.asFuture<void>();
      if (cancelToken == null) {
        await bodyDone;
      } else {
        removeCancelListener = cancelToken.onCancel((String reason) {
          unawaited(stop(reason));
        });
        await bodyDone;
      }
      if (!stopped) {
        stopped = true;
        await request.sink.close();
      }
      removeCancelListener?.call();
    } on Object catch (error, stackTrace) {
      removeCancelListener?.call();
      if (!stopped) {
        request.sink.addError(error, stackTrace);
        await request.sink.close();
      }
    }
  }

  void _reportRequestProgress(
    RestTransferProgressCallback? onProgress,
    int sentBytes,
    int totalBytes,
  ) {
    onProgress?.call(
      RestTransferProgress(
        sentBytes: sentBytes,
        totalSentBytes: totalBytes,
      ),
    );
  }

  Future<http.StreamedResponse> _sendRequest(
    http.BaseRequest request, {
    required CancelToken? token,
    required Duration timeout,
  }) {
    final Future<http.StreamedResponse> sendFuture =
        _http.send(request).timeout(timeout);
    if (token == null) return sendFuture;
    return Future.any<http.StreamedResponse>(<Future<http.StreamedResponse>>[
      sendFuture,
      token.whenCancelled.then<http.StreamedResponse>(
        (String reason) => throw RequestCancelledException(reason),
      ),
    ]);
  }

  Future<List<int>> _readResponseBody(
    Stream<List<int>> stream, {
    required Future<void> cancelFuture,
    required String Function() cancelReason,
    required RestTransferProgressCallback? onProgress,
    required int? totalBytes,
  }) {
    final Completer<List<int>> result = Completer<List<int>>();
    final List<int> bytes = <int>[];
    StreamSubscription<List<int>>? subscription;
    bool cancelled = false;
    int received = 0;

    Future<void> cancelSubscription() async {
      if (cancelled) return;
      cancelled = true;
      await subscription?.cancel();
      if (!result.isCompleted) {
        result.completeError(RequestCancelledException(cancelReason()));
      }
    }

    subscription = stream.listen(
      (List<int> chunk) {
        bytes.addAll(chunk);
        received += chunk.length;
        onProgress?.call(
          RestTransferProgress(
            receivedBytes: received,
            totalReceivedBytes: totalBytes,
          ),
        );
      },
      onError: (Object error, StackTrace stackTrace) {
        if (!result.isCompleted) result.completeError(error, stackTrace);
      },
      onDone: () {
        if (!result.isCompleted) result.complete(bytes);
      },
    );
    unawaited(cancelFuture.then<void>((_) => cancelSubscription()));
    return result.future;
  }

  dynamic _tryDecode(
    String raw,
    Map<String, String> headers,
    List<int> rawBytes,
  ) {
    if (raw.isEmpty) return null;
    final String? contentType =
        headers['content-type'] ?? headers['Content-Type'];
    if (contentType == null) return raw;
    if (contentType.toLowerCase().trimLeft().startsWith('multipart/')) {
      return RestMultipartResponse.parse(
        rawBytes,
        contentType: contentType,
        maxParts: maxMultipartParts,
        maxBytes: maxMultipartBytes,
      );
    }
    if (contentType.contains('application/json') ||
        contentType.contains('+json')) {
      try {
        return jsonDecode(raw);
      } catch (_) {
        return raw;
      }
    }
    return raw;
  }

  @override
  Future<void> close() async {
    if (_ownsHttp) _http.close();
  }
}
