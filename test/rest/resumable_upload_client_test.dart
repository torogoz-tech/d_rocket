import 'dart:typed_data';

import 'package:d_rocket/d_rocket.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

import '../support/resumable_rest_http_client.dart';

void main() {
  test('uploads chunks with ranges and resumes from the server offset',
      () async {
    final List<http.BaseRequest> requests = <http.BaseRequest>[];
    final MockClient transport = MockClient((http.BaseRequest request) async {
      requests.add(request);
      final int index = requests.length;
      if (index == 1) {
        return http.Response(
          '',
          308,
          headers: const <String, String>{'x-upload-offset': '4'},
        );
      }
      return http.Response(
        '',
        201,
        headers: const <String, String>{'x-upload-offset': '8'},
      );
    });
    final ResumableUploadClient client = ResumableUploadClient(
      httpClient: transport,
    );
    final List<RestTransferProgress> progress = <RestTransferProgress>[];

    try {
      final ResumableAttachmentState result = await client.upload(
        Uri.parse('https://example.test/uploads/item'),
        attachmentId: 'attachment-1',
        bytes: Uint8List.fromList(<int>[1, 2, 3, 4, 5, 6, 7, 8]),
        chunkSize: 4,
        onProgress: progress.add,
      );

      expect(result.committedBytes, 8);
      expect(requests, hasLength(2));
      expect(requests[0].headers['content-range'], 'bytes 0-3/8');
      expect(requests[1].headers['content-range'], 'bytes 4-7/8');
      expect(requests[0].headers['x-upload-id'], 'attachment-1');
      expect(progress.last.sentBytes, 8);
      expect(progress.last.totalSentBytes, 8);
    } finally {
      await client.close();
      transport.close();
    }
  });

  test('starts at a persisted offset without resending committed bytes',
      () async {
    final List<http.BaseRequest> requests = <http.BaseRequest>[];
    final MockClient transport = MockClient((http.BaseRequest request) async {
      requests.add(request);
      return http.Response(
        '',
        200,
        headers: const <String, String>{'x-upload-offset': '6'},
      );
    });
    final ResumableUploadClient client = ResumableUploadClient(
      httpClient: transport,
    );

    try {
      final ResumableAttachmentState result = await client.upload(
        Uri.parse('https://example.test/uploads/item'),
        attachmentId: 'attachment-2',
        bytes: Uint8List.fromList(<int>[1, 2, 3, 4, 5, 6]),
        chunkSize: 4,
        resumeFrom: 4,
      );

      expect(result.committedBytes, 6);
      expect(requests, hasLength(1));
      expect(requests.single.headers['content-range'], 'bytes 4-5/6');
    } finally {
      await client.close();
      transport.close();
    }
  });

  test('cancellation prevents a subsequent chunk from being sent', () async {
    final List<http.BaseRequest> requests = <http.BaseRequest>[];
    final MockClient transport = MockClient((http.BaseRequest request) async {
      requests.add(request);
      return http.Response(
        '',
        200,
        headers: const <String, String>{'x-upload-offset': '4'},
      );
    });
    final ResumableUploadClient client = ResumableUploadClient(
      httpClient: transport,
    );
    final CancelToken token = CancelToken();

    try {
      final Future<ResumableAttachmentState> operation = client.upload(
        Uri.parse('https://example.test/uploads/item'),
        attachmentId: 'attachment-3',
        bytes: Uint8List.fromList(<int>[1, 2, 3, 4, 5, 6, 7, 8]),
        chunkSize: 4,
        cancelToken: token,
        onProgress: (RestTransferProgress value) {
          if (value.sentBytes == 4) token.cancel('user cancelled');
        },
      );

      await expectLater(operation, throwsA(isA<RequestCancelledException>()));
      expect(requests, hasLength(1));
    } finally {
      await client.close();
      transport.close();
    }
  });

  test('rejects a response without an acknowledged offset', () async {
    final MockClient transport = MockClient(
      (_) async => http.Response('', 201),
    );
    final ResumableUploadClient client = ResumableUploadClient(
      httpClient: transport,
    );

    try {
      await expectLater(
        client.upload(
          Uri.parse('https://example.test/uploads/item'),
          attachmentId: 'attachment-4',
          bytes: Uint8List.fromList(<int>[1]),
        ),
        throwsA(isA<FormatException>()),
      );
    } finally {
      await client.close();
      transport.close();
    }
  });

  test('rejects redirect statuses other than 308', () async {
    final MockClient transport = MockClient(
      (_) async => http.Response('', 307),
    );
    final ResumableUploadClient client = ResumableUploadClient(
      httpClient: transport,
    );

    try {
      await expectLater(
        client.upload(
          Uri.parse('https://example.test/uploads/item'),
          attachmentId: 'attachment-5',
          bytes: Uint8List.fromList(<int>[1]),
        ),
        throwsA(isA<http.ClientException>()),
      );
    } finally {
      await client.close();
      transport.close();
    }
  });

  test('uses the configured d_rocket HttpClient for each resumable chunk',
      () async {
    final ResumableRestHttpClient transport =
        ResumableRestHttpClient(<int>[4, 8]);
    final ResumableUploadClient client = ResumableUploadClient(
      restClient: transport,
    );

    try {
      final ResumableAttachmentState result = await client.upload(
        Uri.parse('https://example.test/uploads/item'),
        attachmentId: 'attachment-rest',
        bytes: Uint8List.fromList(<int>[1, 2, 3, 4, 5, 6, 7, 8]),
        chunkSize: 4,
      );

      expect(result.committedBytes, 8);
      expect(transport.requests, hasLength(2));
      expect(transport.requests[0].headers['X-Upload-Id'], 'attachment-rest');
      expect(
        transport.requests[0].headers['Content-Range'],
        'bytes 0-3/8',
      );
      expect(transport.requests[0].body, <int>[1, 2, 3, 4]);
      expect(transport.requests[1].headers['Content-Range'], 'bytes 4-7/8');
    } finally {
      await client.close();
    }
  });
}
