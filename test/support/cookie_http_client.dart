import 'package:http/http.dart' as http;

class CookieHttpClient extends http.BaseClient {
  final List<http.BaseRequest> requests = <http.BaseRequest>[];
  bool wasClosed = false;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requests.add(request);
    final bool login = request.url.path == '/login';
    return http.StreamedResponse(
      Stream<List<int>>.value(<int>[]),
      200,
      headers: login
          ? const <String, String>{
              'content-type': 'application/json',
              'set-cookie': 'session=abc; Path=/; Secure',
            }
          : const <String, String>{'content-type': 'application/json'},
      contentLength: 0,
      request: request,
    );
  }

  @override
  void close() => wasClosed = true;
}
