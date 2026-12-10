import 'package:d_rocket/d_rocket.dart';

class RetryAfterHttpClient implements HttpClient {
  RetryAfterHttpClient(this.failures);

  final List<Object> failures;
  int calls = 0;

  @override
  Future<RestResponse<dynamic>> execute(
    RestRequest request, {
    required Decoder<dynamic> decoder,
    CancelToken? cancelToken,
  }) async {
    if (calls < failures.length) {
      throw failures[calls++];
    }
    calls++;
    return RestResponse<dynamic>(
      statusCode: 200,
      headers: const <String, String>{},
      body: const <String, Object?>{'ok': true},
      rawBody: '{"ok":true}',
      request: request,
    );
  }

  @override
  Future<void> close() async {}
}
