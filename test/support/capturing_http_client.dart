import 'package:d_rocket/d_rocket.dart';

/// Captures requests before delegating them to another HTTP client.
class CapturingHttpClient implements HttpClient {
  CapturingHttpClient(this.requests, this.inner);

  final List<RestRequest> requests;
  final HttpClient inner;

  @override
  Future<RestResponse<dynamic>> execute(
    RestRequest request, {
    required Decoder<dynamic> decoder,
    CancelToken? cancelToken,
  }) {
    requests.add(request);
    return inner.execute(
      request,
      decoder: decoder,
      cancelToken: cancelToken,
    );
  }

  @override
  Future<void> close() => inner.close();
}
