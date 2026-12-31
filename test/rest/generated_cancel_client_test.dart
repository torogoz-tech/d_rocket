import 'package:d_rocket/d_rocket.dart';
import 'package:test/test.dart';

import '../fixtures/cancel_client_fixture.dart';

class _CancelHttpClient implements HttpClient {
  RestRequest? request;

  @override
  Future<RestResponse<dynamic>> execute(
    RestRequest request, {
    required Decoder<dynamic> decoder,
    CancelToken? cancelToken,
  }) async {
    this.request = request;
    return RestResponse<dynamic>(
      statusCode: 200,
      headers: const <String, String>{},
      body: <String, Object?>{'ok': true},
      rawBody: '',
      request: request,
    );
  }

  @override
  Future<void> close() async {}
}

void main() {
  test('generated REST contract propagates CancelToken transport metadata',
      () async {
    final _CancelHttpClient transport = _CancelHttpClient();
    final CancelClientFixture client = createCancelClientFixture(
      config: RestClientConfig(client: transport),
    );
    final CancelToken token = CancelToken();
    void onProgress(RestTransferProgress progress) {}

    await client.load(token, onProgress);

    expect(transport.request?.cancelToken, same(token));
    expect(transport.request?.onProgress, same(onProgress));
    expect(transport.request?.queryParameters, isEmpty);
    expect(transport.request?.headers, isEmpty);
    expect(transport.request?.body, isNull);
  });
}
