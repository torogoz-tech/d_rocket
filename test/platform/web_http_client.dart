import 'package:d_rocket/d_rocket.dart';

class WebHttpClient implements HttpClient {
  WebHttpClient(this.body);

  final Map<String, Object?> body;

  @override
  Future<RestResponse<dynamic>> execute(
    RestRequest request, {
    required Decoder<dynamic> decoder,
    CancelToken? cancelToken,
  }) async {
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
