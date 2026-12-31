import 'package:http/http.dart' as http;

class StreamingResponseHttpClient extends http.BaseClient {
  StreamingResponseHttpClient(this.response);

  final http.StreamedResponse response;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    return response;
  }
}
