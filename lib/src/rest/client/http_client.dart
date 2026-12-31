import 'package:d_rocket/d_rocket.dart';

/// Abstract contract implemented by every HTTP backend.
///
/// `d_rocket` (Layer 2 — REST with steroids) includes a default
/// implementation backed by `package:http`, but consumers can replace it:
/// ```dart
/// dRest.client = MyDioRestClient;
/// ```
abstract class HttpClient {
  /// Executes a request and returns a raw response whose body has not yet
  /// been decoded to a concrete type. [RestClient] applies the [Decoder].
  ///
  /// (new): accepts an optional
  /// [CancelToken]. When the token is cancelled
  /// mid-flight, the implementation must abort the
  /// in-flight socket and the returned [Future]
  /// fails with a [RequestCancelledException]
  /// (carrying the reason from `token.cancel(...)`).
  /// Implementations that cannot honour the token
  /// must still complete the call (cancellation
  /// is best-effort).
  Future<RestResponse<dynamic>> execute(
    RestRequest request, {
    required Decoder<dynamic> decoder,
    CancelToken? cancelToken,
  });

  /// Releases resources. The default implementation is a no-op.
  Future<void> close() async {}
}
