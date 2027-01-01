import 'dart:async';

import 'package:d_rocket/d_rocket.dart';

/// Global configuration for the `d_rocket` runtime (Layer 2 — REST with
/// steroids). Applications commonly use one instance per API boundary.
/// ([dRest]).
class RestConfig {
  HttpClient httpClient;
  final List<RestInterceptor> interceptors;
  final Duration defaultTimeout;
  final Map<String, String> defaultHeaders;
  final IdentitySessionManager? identity;

  RestConfig({
    HttpClient? httpClient,
    this.interceptors = const <RestInterceptor>[],
    this.defaultTimeout = const Duration(seconds: 30),
    this.defaultHeaders = const <String, String>{},
    this.identity,
  }) : httpClient = httpClient ??
            HttpPackageClient(
                defaultTimeout: defaultTimeout, interceptors: interceptors);
}

/// Singleton accessible through `dRest.client`, `dRest.config` and related APIs.
class DRest {
  DRest._();
  static final DRest instance = DRest._();

  RestConfig _config = RestConfig();
  RestConfig get config => _config;

  RestQueryCache _queryCache = RestQueryCache();

  /// Instance-scoped reactive REST query cache.
  RestQueryCache get queryCache => _queryCache;

  HttpClient get client => _config.httpClient;

  /// Initializes the runtime with an HTTP client and optional interceptors.
  ///
  /// Passing a custom [httpClient] enables alternative implementations without
  /// losing the interceptor configuration. When omitted, `HttpPackageClient`
  /// is used.
  void useDefaults({
    HttpClient? httpClient,
    List<RestInterceptor> interceptors = const <RestInterceptor>[],
    Duration defaultTimeout = const Duration(seconds: 30),
    Map<String, String> defaultHeaders = const <String, String>{},
    IdentitySessionManager? identity,
  }) {
    unawaited(_queryCache.dispose());
    _queryCache = RestQueryCache(identity: identity);
    final HttpClient baseClient = httpClient ??
        HttpPackageClient(
          defaultTimeout: defaultTimeout,
          interceptors: interceptors,
        );
    final HttpClient client = identity == null
        ? baseClient
        : IdentityHttpClient(inner: baseClient, identity: identity);
    _config = RestConfig(
      httpClient: client,
      interceptors: interceptors,
      defaultTimeout: defaultTimeout,
      defaultHeaders: defaultHeaders,
      identity: identity,
    );
  }

  /// Clears cached query values and invalidates late in-flight responses.
  Future<void> clearQueryCache() => _queryCache.clear();

  /// Replaces the [HttpClient] at runtime, which is useful for tests or for a
  /// transport backed by another HTTP implementation.
  set client(HttpClient client) {
    _config.httpClient = client;
  }

  /// Instance helpers called by generated code to serialize and deserialize
  /// bodies using the `Serializer` re-exported by d_rocket.
  String encodeBody<T>(T value) => Serializer.toJson<T>(value);
  T decodeBody<T>(dynamic data) => Serializer.fromDynamic<T>(data);
}

/// Convenience access to `dRest.client`, `dRest.config` and related settings.
final DRest dRest = DRest.instance;

/// Helper called by generated code to invoke the client and decode its result.
///
/// Returns `null` when the body is `null` and `T` permits it, using Dart's
/// runtime nullability check (`null is T`). For non-nullable types, a `null`
/// body is passed to [decoder], which decides whether to throw or return a
/// default value.
Future<T> invokeRequest<T>(
  RestRequest request,
  Decoder<dynamic> decoder, {
  HttpClient? client,
}) async {
  final HttpClient effectiveClient = client ?? dRest.client;
  final RestResponse<dynamic> raw = await effectiveClient.execute(
    request,
    decoder: decoder,
  );

  // Case 1: null body and nullable T → return null.
  if (raw.body == null && null is T) {
    return null as T;
  }

  // Case 2: body already has the expected type (or a subtype) -> cast directly.
  if (raw.body is T) {
    return raw.body as T;
  }

  // Case 3: let the decoder decide.
  return decoder(raw.body) as T;
}

/// Invokes a request whose decoder needs the complete HTTP response.
///
/// This is useful for paginated contracts where the body contains items while
/// RFC 8288 `Link` headers contain the navigation links. The regular
/// [invokeRequest] helper remains body-oriented for backwards compatibility.
Future<T> invokeResponse<T>(
  RestRequest request,
  T Function(RestResponse<dynamic> response) decoder, {
  HttpClient? client,
}) async {
  final HttpClient effectiveClient = client ?? dRest.client;
  final RestResponse<dynamic> raw = await effectiveClient.execute(
    request,
    decoder: (dynamic data) => data,
  );
  return decoder(raw);
}

/// Invokes and decodes a [RestPage] while preserving response headers.
Future<RestPage<T>> invokePageRequest<T>(
  RestRequest request,
  RestPage<T> Function(RestResponse<dynamic> response) decoder, {
  HttpClient? client,
}) {
  return invokeResponse<RestPage<T>>(
    request,
    decoder,
    client: client,
  );
}
