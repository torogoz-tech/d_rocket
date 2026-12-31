import 'dart:async';

import 'package:d_rocket/d_rocket.dart';
import 'package:http/http.dart' as http;
import 'package:test/test.dart';

import '../support/controlled_download_http_client.dart';

void main() {
  test('confirms resumed chunks only after the consumer processes them',
      () async {
    final ControlledDownloadHttpClient transport = ControlledDownloadHttpClient(
      stream: Stream<List<int>>.fromIterable(<List<int>>[
        <int>[4, 5],
        <int>[6],
      ]),
      statusCode: 206,
      headers: const <String, String>{
        'content-length': '3',
        'content-range': 'bytes 3-5/6',
        'etag': '"file-v2"',
      },
    );
    final List<ResumableAttachmentChunk> chunks = <ResumableAttachmentChunk>[];
    final List<ResumableAttachmentState> checkpoints =
        <ResumableAttachmentState>[];
    final ResumableDownloadClient client = ResumableDownloadClient(
      httpClient: transport,
      policy: const TransportPolicy(),
    );

    final ResumableAttachmentState state = await client.download(
      Uri.parse('https://cdn.example.test/file.bin'),
      attachmentId: 'file-42',
      resumeFrom: 3,
      ifRange: '"file-v1"',
      onChunk: (ResumableAttachmentChunk chunk) async {
        chunks.add(chunk);
      },
      onCheckpoint: checkpoints.add,
    );

    expect(transport.requests.single.headers['Range'], 'bytes=3-');
    expect(transport.requests.single.headers['If-Range'], '"file-v1"');
    expect(chunks.map((chunk) => chunk.offset), <int>[3, 5]);
    expect(chunks.last.isFinal, isTrue);
    expect(checkpoints.map((item) => item.committedBytes), <int>[3, 5, 6]);
    expect(state.committedBytes, 6);
    expect(state.validator, '"file-v2"');
    client.close();
  });

  test('accepts a persisted state and reuses its HTTP validator', () async {
    final ControlledDownloadHttpClient transport = ControlledDownloadHttpClient(
      stream: Stream<List<int>>.value(<int>[4, 5]),
      statusCode: 206,
      headers: const <String, String>{
        'content-length': '2',
        'content-range': 'bytes 4-5/6',
      },
    );
    final ResumableDownloadClient client = ResumableDownloadClient(
      httpClient: transport,
      policy: const TransportPolicy(),
    );

    final ResumableAttachmentState state = await client.download(
      Uri.parse('https://cdn.example.test/file.bin'),
      attachmentId: 'file-42',
      resumeState: const ResumableAttachmentState(
        attachmentId: 'file-42',
        totalBytes: 6,
        committedBytes: 4,
        validator: '"file-v1"',
      ),
      onChunk: (ResumableAttachmentChunk _) {},
    );

    expect(transport.requests.single.headers['Range'], 'bytes=4-');
    expect(transport.requests.single.headers['If-Range'], '"file-v1"');
    expect(state.committedBytes, 6);
    expect(state.validator, '"file-v1"');
    client.close();
  });

  test('resets the checkpoint when the server ignores a range request',
      () async {
    final ControlledDownloadHttpClient transport = ControlledDownloadHttpClient(
      stream: Stream<List<int>>.value(<int>[1, 2, 3]),
      statusCode: 200,
      headers: const <String, String>{'content-length': '3'},
    );
    final List<int> offsets = <int>[];
    final ResumableDownloadClient client = ResumableDownloadClient(
      httpClient: transport,
      policy: const TransportPolicy(),
    );

    final ResumableAttachmentState state = await client.download(
      Uri.parse('https://cdn.example.test/file.bin'),
      attachmentId: 'file-42',
      resumeFrom: 99,
      onChunk: (ResumableAttachmentChunk chunk) {
        offsets.add(chunk.offset);
      },
    );

    expect(offsets, <int>[0]);
    expect(state.committedBytes, 3);
    client.close();
  });

  test('uses the current full-response size after a range fallback', () async {
    final ControlledDownloadHttpClient transport = ControlledDownloadHttpClient(
      stream: Stream<List<int>>.value(<int>[1, 2, 3]),
      statusCode: 200,
      headers: const <String, String>{'content-length': '3'},
    );
    final ResumableDownloadClient client = ResumableDownloadClient(
      httpClient: transport,
      policy: const TransportPolicy(),
    );

    final ResumableAttachmentState state = await client.download(
      Uri.parse('https://cdn.example.test/file.bin'),
      attachmentId: 'file-42',
      resumeState: const ResumableAttachmentState(
        attachmentId: 'file-42',
        totalBytes: 100,
        committedBytes: 40,
        validator: '"old"',
      ),
      onChunk: (ResumableAttachmentChunk _) {},
    );

    expect(state.totalBytes, 3);
    expect(state.committedBytes, 3);
    client.close();
  });

  test('does not advance a checkpoint when chunk processing fails', () async {
    final ControlledDownloadHttpClient transport = ControlledDownloadHttpClient(
      stream: Stream<List<int>>.value(<int>[1, 2]),
      headers: const <String, String>{'content-length': '2'},
    );
    final List<int> checkpoints = <int>[];
    final ResumableDownloadClient client = ResumableDownloadClient(
      httpClient: transport,
      policy: const TransportPolicy(),
    );

    await expectLater(
      client.download(
        Uri.parse('https://cdn.example.test/file.bin'),
        attachmentId: 'file-42',
        onChunk: (ResumableAttachmentChunk _) {
          throw StateError('disk write failed');
        },
        onCheckpoint: (ResumableAttachmentState state) {
          checkpoints.add(state.committedBytes);
        },
      ),
      throwsA(isA<StateError>()),
    );
    expect(checkpoints, <int>[0]);
    client.close();
  });

  test('reports an HTTP error before requiring a content length', () async {
    final ControlledDownloadHttpClient transport = ControlledDownloadHttpClient(
      stream: Stream<List<int>>.value(<int>[1]),
      statusCode: 404,
    );
    final ResumableDownloadClient client = ResumableDownloadClient(
      httpClient: transport,
      policy: const TransportPolicy(),
    );

    await expectLater(
      client.download(
        Uri.parse('https://cdn.example.test/file.bin'),
        attachmentId: 'file-42',
        onChunk: (ResumableAttachmentChunk _) {},
      ),
      throwsA(isA<http.ClientException>()),
    );
    client.close();
  });
}
