import 'package:d_rocket/d_rocket.dart';

class ResumableRestHttpClient implements HttpClient {
  ResumableRestHttpClient(this.offsets);

  final List<int> offsets;
  final List<RestRequest> requests = <RestRequest>[];
  int _responseIndex = 0;

  @override
  Future<RestResponse<dynamic>> execute(
    RestRequest request, {
    required Decoder<dynamic> decoder,
    CancelToken? cancelToken,
  }) async {
    requests.add(request);
    final int offset = offsets[_responseIndex++];
    return RestResponse<dynamic>(
      statusCode: 200,
      headers: <String, String>{'x-upload-offset': '$offset'},
      rawBody: '',
      request: request,
    );
  }

  @override
  Future<void> close() async {}
}
