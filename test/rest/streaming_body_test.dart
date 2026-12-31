import 'dart:async';
import 'dart:convert';

import 'package:d_rocket/d_rocket.dart';
import 'package:http/http.dart' as http;
import 'package:test/test.dart';

class _StreamingHttpClient extends http.BaseClient {
  List<int>? bytes;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    bytes = await request.finalize().fold<List<int>>(<int>[], (
      List<int> result,
      List<int> chunk,
    ) {
      result.addAll(chunk);
      return result;
    });
    return http.StreamedResponse(
      Stream<List<int>>.value(utf8.encode('{"ok":true}')),
      200,
      headers: const <String, String>{'content-type': 'application/json'},
    );
  }
}

void main() {
  test('streams request chunks and reports progress', () async {
    final _StreamingHttpClient transport = _StreamingHttpClient();
    final List<RestTransferProgress> progress = <RestTransferProgress>[];
    final List<RestTransferProgress> requestProgress = <RestTransferProgress>[];
    final Completer<void> requestProgressCompleted = Completer<void>();
    final HttpPackageClient client = HttpPackageClient(client: transport);
    final RestResponse<dynamic> response = await client.execute(
      RestRequest(
        method: 'POST',
        baseUrl: 'https://example.test',
        path: '/upload',
        body: RestStreamingBody(
          chunks: Stream<List<int>>.fromIterable(<List<int>>[
            <int>[1, 2],
            <int>[3, 4],
          ]),
          totalBytes: 4,
          onProgress: progress.add,
        ),
        onProgress: (RestTransferProgress value) {
          requestProgress.add(value);
          if (value.sentBytes == 4 && !requestProgressCompleted.isCompleted) {
            requestProgressCompleted.complete();
          }
        },
      ),
      decoder: (Object? value) => value,
    );

    expect(response.statusCode, 200);
    expect(transport.bytes, <int>[1, 2, 3, 4]);
    expect(progress.last.sentBytes, 4);
    expect(progress.last.uploadFraction, 1);
    await requestProgressCompleted.future.timeout(const Duration(seconds: 1));
    expect(
        requestProgress.any((RestTransferProgress value) =>
            value.sentBytes == 4 && value.uploadFraction == 1),
        isTrue);
    expect(
        requestProgress
            .any((RestTransferProgress value) => value.receivedBytes > 0),
        isTrue);
    await client.close();
  });

  test('cancellation stops an in-flight streaming request body', () async {
    final StreamController<List<int>> chunks = StreamController<List<int>>();
    final Completer<void> sourceListening = Completer<void>();
    final Completer<void> sourceCancellation = Completer<void>();
    chunks.onCancel = () {
      if (!sourceCancellation.isCompleted) sourceCancellation.complete();
    };
    chunks.onListen = () {
      if (!sourceListening.isCompleted) sourceListening.complete();
    };
    final _StreamingHttpClient transport = _StreamingHttpClient();
    final HttpPackageClient client = HttpPackageClient(client: transport);
    final CancelToken token = CancelToken();

    try {
      final Future<RestResponse<dynamic>> operation = client.execute(
        RestRequest(
          method: 'POST',
          baseUrl: 'https://example.test',
          path: '/upload',
          body: RestStreamingBody(chunks: chunks.stream),
        ),
        decoder: (Object? value) => value,
        cancelToken: token,
      );
      await sourceListening.future.timeout(const Duration(seconds: 1));
      token.cancel('upload canceled');

      await expectLater(operation, throwsA(isA<RequestCancelledException>()));
      await sourceCancellation.future.timeout(const Duration(seconds: 1));
    } finally {
      await client.close();
      await chunks.close();
    }
  });
}
