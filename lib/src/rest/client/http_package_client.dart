import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:d_rocket/d_rocket.dart';

import 'http_transport_pool.dart';

/// Default [HttpClient] implementation backed by `package:http`.
class HttpPackageClient implements HttpClient {
  final HttpTransportPool _pool;
  final List<RestInterceptor> interceptors;

  /// Deadline from transport dispatch through the final response byte.
  /// A request-specific timeout takes precedence.
  final Duration defaultTimeout;
  final int maxMultipartParts;
  final int? maxMultipartBytes;

  HttpPackageClient({
    http.Client? client,
    List<RestInterceptor> interceptors = const <RestInterceptor>[],
    this.defaultTimeout = const Duration(seconds: 30),
    this.maxMultipartParts = 100,
    this.maxMultipartBytes,
    CookieJar? cookieJar,
  })  : _pool = HttpTransportPool(client),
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
    final initialToken = cancelToken ?? request.cancelToken;
    if (initialToken?.isCancelled ?? false) {
      throw RequestCancelledException(initialToken!.reason ?? 'cancelled');
    }
    final CompositeInterceptor chain = CompositeInterceptor(interceptors);
    final RestRequest req = await chain.onRequest(request);

    final token = cancelToken ?? req.cancelToken ?? request.cancelToken;
    if (token?.isCancelled ?? false) {
      throw RequestCancelledException(token!.reason ?? 'cancelled');
    }
    final uri = Uri.parse(req.fullUrl);
    final body = req.body;
    final exchange = _pool.acquire();
    try {
      final http.StreamedResponse streamed;
      final List<int> rawBytes;
      try {
        final http.BaseRequest outgoing;
        if (body is RestStreamingBody) {
          outgoing = http.AbortableStreamedRequest(req.method, uri,
              abortTrigger: exchange.abortTrigger)
            ..contentLength = body.totalBytes;
          if (body.contentType != null) {
            outgoing.headers['Content-Type'] = body.contentType!;
          }
          outgoing.headers.addAll(req.headers);
        } else {
          final regular = http.AbortableRequest(req.method, uri,
              abortTrigger: exchange.abortTrigger)
            ..headers.addAll(req.headers);
          outgoing = regular;
          if (body is String) {
            regular.body = body;
          } else if (body is List<int>) {
            regular.bodyBytes = body;
          } else if (body != null) {
            throw RestConfigException(
              'Unsupported body type for RestRequest: ${body.runtimeType}. '
              'Use String, List<int>, or annotate the parameter with '
              '`@RawBody()` to bypass serialisation.',
            );
          }
          if (body != null) {
            final length = regular.bodyBytes.length;
            req.onProgress?.call(RestTransferProgress(
                sentBytes: length, totalSentBytes: length));
          }
        }
        (streamed, rawBytes) = await exchange.send(
          outgoing,
          timeout: req.timeout ?? defaultTimeout,
          token: token,
          upload: body is RestStreamingBody ? body : null,
          onProgress: req.onProgress,
        );
      } finally {
        _pool.release(exchange);
      }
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
    }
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
    _pool.close();
  }
}
