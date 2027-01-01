import 'dart:convert';

import 'package:d_rocket/d_rocket.dart';
import 'package:test/test.dart';

import '../support/multipart_response_http_client.dart';

void main() {
  test('parses text and binary parts with a quoted boundary', () {
    final List<int> bytes = _multipartBytes(
      boundary: 'response-boundary',
      parts: <({Map<String, String> headers, List<int> bytes})>[
        (
          headers: const <String, String>{
            'Content-Disposition': 'form-data; name="message"',
            'Content-Type': 'text/plain; charset=utf-8',
          },
          bytes: utf8.encode('hello'),
        ),
        (
          headers: const <String, String>{
            'Content-Disposition':
                'form-data; name="document"; filename="a.bin"',
            'Content-Type': 'application/octet-stream',
          },
          bytes: <int>[0, 255, 1, 2],
        ),
      ],
    );

    final RestMultipartResponse response = RestMultipartResponse.parse(
      bytes,
      contentType: 'multipart/mixed; boundary="response-boundary"',
    );

    expect(response.parts, hasLength(2));
    expect(response.parts[0].name, 'message');
    expect(response.parts[0].text, 'hello');
    expect(response.parts[1].name, 'document');
    expect(response.parts[1].filename, 'a.bin');
    expect(response.parts[1].bytes, <int>[0, 255, 1, 2]);
  });

  test('ignores multipart preamble and epilogue', () {
    final List<int> bytes = <int>[
      ...utf8.encode('preamble\r\n'),
      ..._multipartBytes(
        boundary: 'boundary',
        parts: <({Map<String, String> headers, List<int> bytes})>[
          (
            headers: const <String, String>{
              'Content-Disposition': 'attachment; name="item"',
            },
            bytes: utf8.encode('value'),
          ),
        ],
      ),
      ...utf8.encode('epilogue'),
    ];

    final RestMultipartResponse response = RestMultipartResponse.parse(
      bytes,
      contentType: 'multipart/mixed; boundary=boundary',
    );

    expect(response.parts.single.text, 'value');
  });

  test('rejects a response without a boundary', () {
    expect(
      () => RestMultipartResponse.parse(
        utf8.encode('body'),
        contentType: 'multipart/mixed',
      ),
      throwsFormatException,
    );
  });

  test('rejects a malformed part header block', () {
    final List<int> bytes = utf8.encode(
      '--boundary\r\nContent-Disposition: attachment\r\nvalue\r\n'
      '--boundary--\r\n',
    );

    expect(
      () => RestMultipartResponse.parse(
        bytes,
        contentType: 'multipart/mixed; boundary=boundary',
      ),
      throwsFormatException,
    );
  });

  test('decodes RFC 5987 extended filenames', () {
    final RestMultipartResponse response = RestMultipartResponse.parse(
      _multipartBytes(
        boundary: 'extended',
        parts: <({Map<String, String> headers, List<int> bytes})>[
          (
            headers: const <String, String>{
              'Content-Disposition':
                  "attachment; filename*=UTF-8''report%20%C3%A1.pdf",
            },
            bytes: <int>[1],
          ),
        ],
      ),
      contentType: 'multipart/mixed; boundary=extended',
    );

    expect(response.parts.single.filename, 'report á.pdf');
  });

  test('enforces response size and part-count limits with typed errors', () {
    final List<int> payload = _multipartBytes(
      boundary: 'limited',
      parts: <({Map<String, String> headers, List<int> bytes})>[
        (
          headers: const <String, String>{'Content-Type': 'text/plain'},
          bytes: utf8.encode('one'),
        ),
        (
          headers: const <String, String>{'Content-Type': 'text/plain'},
          bytes: utf8.encode('two'),
        ),
      ],
    );

    expect(
      () => RestMultipartResponse.parse(
        payload,
        contentType: 'multipart/mixed; boundary=limited',
        maxParts: 1,
      ),
      throwsA(isA<RestMultipartException>()),
    );
    expect(
      () => RestMultipartResponse.parse(
        payload,
        contentType: 'multipart/mixed; boundary=limited',
        maxBytes: payload.length - 1,
      ),
      throwsA(isA<RestMultipartException>()),
    );
  });

  test('parses multipart byte ranges using the same binary-safe parts', () {
    final RestMultipartResponse response = RestMultipartResponse.parse(
      _multipartBytes(
        boundary: 'ranges',
        parts: <({Map<String, String> headers, List<int> bytes})>[
          (
            headers: const <String, String>{
              'Content-Range': 'bytes 0-2/6',
              'Content-Type': 'application/octet-stream',
            },
            bytes: <int>[10, 20, 30],
          ),
        ],
      ),
      contentType: 'multipart/byteranges; boundary=ranges',
    );

    expect(response.parts.single.headers['content-range'], 'bytes 0-2/6');
    expect(response.parts.single.bytes, <int>[10, 20, 30]);
  });

  test('HttpPackageClient exposes multipart responses without losing bytes',
      () async {
    const String boundary = 'http-boundary';
    final List<int> payload = _multipartBytes(
      boundary: boundary,
      parts: <({Map<String, String> headers, List<int> bytes})>[
        (
          headers: const <String, String>{
            'Content-Disposition': 'attachment; name="file"',
          },
          bytes: <int>[0, 255, 7],
        ),
      ],
    );
    final MultipartResponseHttpClient transport = MultipartResponseHttpClient(
      bytes: payload,
      contentType: 'multipart/mixed; boundary=$boundary',
    );
    final HttpPackageClient client = HttpPackageClient(client: transport);

    final RestResponse<dynamic> response = await client.execute(
      const RestRequest(
          method: 'GET', baseUrl: 'https://example.test', path: '/'),
      decoder: (Object? value) => value,
    );

    expect(response.body, isA<RestMultipartResponse>());
    final RestMultipartResponse multipart =
        response.body! as RestMultipartResponse;
    expect(multipart.parts.single.bytes, <int>[0, 255, 7]);
    await client.close();
  });

  test('HttpPackageClient exposes multipart limit violations as typed errors',
      () async {
    const String boundary = 'limited-http';
    final List<int> payload = _multipartBytes(
      boundary: boundary,
      parts: <({Map<String, String> headers, List<int> bytes})>[
        (
          headers: const <String, String>{'Content-Type': 'text/plain'},
          bytes: utf8.encode('payload'),
        ),
      ],
    );
    final HttpPackageClient client = HttpPackageClient(
      client: MultipartResponseHttpClient(
        bytes: payload,
        contentType: 'multipart/mixed; boundary=$boundary',
      ),
      maxMultipartBytes: payload.length - 1,
    );

    await expectLater(
      client.execute(
        const RestRequest(method: 'GET', path: '/'),
        decoder: (Object? value) => value,
      ),
      throwsA(isA<RestMultipartException>()),
    );
    await client.close();
  });
}

List<int> _multipartBytes({
  required String boundary,
  required List<({Map<String, String> headers, List<int> bytes})> parts,
}) {
  final List<int> output = <int>[];
  for (final ({Map<String, String> headers, List<int> bytes}) part in parts) {
    output.addAll(utf8.encode('--$boundary\r\n'));
    part.headers.forEach((String name, String value) {
      output.addAll(utf8.encode('$name: $value\r\n'));
    });
    output.addAll(utf8.encode('\r\n'));
    output.addAll(part.bytes);
    output.addAll(utf8.encode('\r\n'));
  }
  output.addAll(utf8.encode('--$boundary--\r\n'));
  return output;
}
