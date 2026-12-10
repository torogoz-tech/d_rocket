import 'dart:async';

import 'package:d_rocket/d_rocket.dart';
import 'package:http/http.dart' as http;
import 'package:test/test.dart';

import '../support/controlled_download_http_client.dart';

void main() {
  test('reports progress and sends Range and If-Range for a resumed download',
      () async {
    final List<RestTransferProgress> progress = <RestTransferProgress>[];
    final ControlledDownloadHttpClient inner = ControlledDownloadHttpClient(
      stream: Stream<List<int>>.fromIterable(<List<int>>[
        <int>[4],
        <int>[5, 6],
      ]),
      statusCode: 206,
      headers: const <String, String>{
        'content-length': '3',
        'content-range': 'bytes 3-5/6',
      },
    );
    final TransportStreamingClient client = TransportStreamingClient(
      httpClient: inner,
      policy: const TransportPolicy(),
    );

    final http.StreamedResponse response = await client.download(
      Uri.parse('https://cdn.example.test/file.bin'),
      resumeFrom: 3,
      ifRange: '"file-v1"',
      onProgress: progress.add,
    );
    expect(await response.stream.toBytes(), <int>[4, 5, 6]);

    expect(inner.requests.single.headers['Range'], 'bytes=3-');
    expect(inner.requests.single.headers['If-Range'], '"file-v1"');
    expect(progress.last.receivedBytes, 6);
    expect(progress.last.totalReceivedBytes, 6);
    expect(progress.last.downloadFraction, 1);
    client.close();
  });

  test('cancels a download stream and reports RequestCancelledException',
      () async {
    final StreamController<List<int>> source = StreamController<List<int>>();
    final ControlledDownloadHttpClient inner = ControlledDownloadHttpClient(
      stream: source.stream,
      headers: const <String, String>{'content-length': '10'},
    );
    final CancelToken token = CancelToken();
    final TransportStreamingClient client = TransportStreamingClient(
      httpClient: inner,
      policy: const TransportPolicy(),
    );

    final http.StreamedResponse response = await client.download(
      Uri.parse('https://cdn.example.test/file.bin'),
      cancelToken: token,
    );
    final Future<void> consumed = expectLater(
      response.stream,
      emitsInOrder(<Matcher>[
        isA<List<int>>(),
        emitsError(isA<RequestCancelledException>()),
      ]),
    );
    source.add(<int>[1, 2]);
    await Future<void>.delayed(Duration.zero);
    token.cancel('screen closed');

    await consumed;
    await source.close();
    client.close();
  });
}
