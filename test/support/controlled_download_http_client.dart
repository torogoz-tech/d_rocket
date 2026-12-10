import 'package:http/http.dart' as http;

class ControlledDownloadHttpClient extends http.BaseClient {
  ControlledDownloadHttpClient({
    required this.stream,
    this.statusCode = 200,
    this.headers = const <String, String>{},
  });

  final Stream<List<int>> stream;
  final int statusCode;
  final Map<String, String> headers;
  final List<http.BaseRequest> requests = <http.BaseRequest>[];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requests.add(request);
    return http.StreamedResponse(stream, statusCode, headers: headers);
  }

  @override
  void close() {}
}
