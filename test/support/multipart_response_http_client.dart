import 'dart:async';

import 'package:http/http.dart' as http;

class MultipartResponseHttpClient extends http.BaseClient {
  MultipartResponseHttpClient({
    required this.bytes,
    required this.contentType,
  });

  final List<int> bytes;
  final String contentType;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    return http.StreamedResponse(
      Stream<List<int>>.value(bytes),
      200,
      headers: <String, String>{'content-type': contentType},
    );
  }
}
