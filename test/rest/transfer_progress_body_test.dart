import 'package:d_rocket/d_rocket.dart';
import 'package:http/http.dart' as http;
import 'package:test/test.dart';

class _BodyProgressHttpClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    await request.finalize().toBytes();
    return http.StreamedResponse(
      Stream<List<int>>.value(<int>[7]),
      200,
      headers: const <String, String>{'content-length': '1'},
    );
  }
}

void main() {
  test('reports progress for a normal binary request body', () async {
    final List<RestTransferProgress> progress = <RestTransferProgress>[];
    final HttpPackageClient client = HttpPackageClient(
      client: _BodyProgressHttpClient(),
    );

    try {
      await client.execute(
        RestRequest(
          method: 'POST',
          baseUrl: 'https://example.test',
          path: '/upload',
          body: <int>[1, 2, 3],
          onProgress: progress.add,
        ),
        decoder: (Object? value) => value,
      );

      expect(
        progress.any(
          (RestTransferProgress value) =>
              value.sentBytes == 3 && value.uploadFraction == 1,
        ),
        isTrue,
      );
    } finally {
      await client.close();
    }
  });
}
