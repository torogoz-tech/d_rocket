import 'package:d_rocket/d_rocket.dart';

class PlatformProofHttpClient implements HttpClient {
  PlatformProofHttpClient(this.body);

  final Map<String, Object?> body;
  int requests = 0;

  @override
  Future<RestResponse<dynamic>> execute(
    RestRequest request, {
    required Decoder<dynamic> decoder,
    CancelToken? cancelToken,
  }) async {
    requests++;
    return RestResponse<dynamic>(
      statusCode: 200,
      headers: const <String, String>{'content-type': 'application/json'},
      body: body,
      rawBody: '{}',
      request: request,
    );
  }

  @override
  Future<void> close() async {}
}
