import 'package:d_rocket/d_rocket.dart';
import 'package:test/test.dart';

void main() {
  test('RestPage preserves typed pagination metadata', () {
    const RestPage<String> page = RestPage<String>(
      items: <String>['a', 'b'],
      nextCursor: 'next',
      hasMore: true,
    );
    expect(page.items, <String>['a', 'b']);
    expect(page.nextCursor, 'next');
    expect(page.hasMore, isTrue);
  });

  test('RestTransferProgress reports upload and download fractions', () {
    const RestTransferProgress progress = RestTransferProgress(
      sentBytes: 25,
      totalSentBytes: 100,
      receivedBytes: 50,
      totalReceivedBytes: 100,
    );
    expect(progress.uploadFraction, 0.25);
    expect(progress.downloadFraction, 0.5);
    expect(progress.isComplete, isFalse);
  });

  test('RestPage round-trips typed items', () {
    const RestPage<int> page = RestPage<int>(
      items: <int>[1, 2],
      nextCursor: 'next',
      hasMore: true,
      totalCount: 4,
    );
    final RestPage<int> restored = RestPage<int>.fromJson(
      page.toJson((int value) => value),
      (Object? value) => (value as num).toInt(),
    );

    expect(restored.items, <int>[1, 2]);
    expect(restored.nextCursor, 'next');
    expect(restored.hasMore, isTrue);
    expect(restored.totalCount, 4);
  });

  test('RestPage reads RFC 8288 Link pagination headers', () {
    final RestResponse<Object?> response = RestResponse<Object?>(
      statusCode: 200,
      headers: <String, String>{
        'link': '<https://api.test/items?page=2>; rel="next", '
            '<https://api.test/items?page=4>; rel="last"',
      },
      body: <String, dynamic>{
        'items': <dynamic>[1, 2],
        'totalCount': 4,
      },
      rawBody: '{"items":[1,2],"totalCount":4}',
      request: const RestRequest(method: 'GET', path: '/items'),
    );

    final RestPage<int> page = RestPage<int>.fromResponse(
      response,
      decodeItem: (Object? value) => (value as num).toInt(),
    );

    expect(page.nextLink, Uri.parse('https://api.test/items?page=2'));
    expect(page.lastLink, Uri.parse('https://api.test/items?page=4'));
    expect(page.hasMore, isTrue);
    expect(page.items, <int>[1, 2]);
    expect(page.totalCount, 4);
  });

  test('invokePageRequest passes headers to a typed page decoder', () async {
    final RestResponse<Object?> response = RestResponse<Object?>(
      statusCode: 200,
      headers: <String, String>{
        'link': '<https://api.test/items?page=2>; rel="next"',
      },
      body: <String, dynamic>{
        'items': <dynamic>[5]
      },
      rawBody: '{"items":[5]}',
      request: const RestRequest(method: 'GET', path: '/items'),
    );
    final RestPage<int> page = await invokePageRequest<int>(
      response.request,
      (RestResponse<Object?> value) => RestPage<int>.fromResponse(
        value,
        decodeItem: (Object? item) => (item as num).toInt(),
      ),
      client: _SingleResponseClient(response),
    );

    expect(page.items, <int>[5]);
    expect(page.nextLink, Uri.parse('https://api.test/items?page=2'));
  });

  test('RestPage ignores malformed Link entries and preserves valid links', () {
    final RestResponse<Object?> response = RestResponse<Object?>(
      statusCode: 200,
      headers: <String, String>{
        'Link': 'not-a-link, <https://api.test/items?page=3>; rel="next", '
            '<https://api.test/items?page=1>; rel="prev previous"',
      },
      body: <String, dynamic>{
        'items': <dynamic>[3]
      },
      rawBody: '{"items":[3]}',
      request: const RestRequest(method: 'GET', path: '/items'),
    );

    final RestPage<int> page = RestPage<int>.fromResponse(
      response,
      decodeItem: (Object? value) => (value as num).toInt(),
    );

    expect(page.nextLink, Uri.parse('https://api.test/items?page=3'));
    expect(page.previousLink, Uri.parse('https://api.test/items?page=1'));
    expect(page.hasMore, isTrue);
  });
}

class _SingleResponseClient implements HttpClient {
  _SingleResponseClient(this.response);

  final RestResponse<Object?> response;

  @override
  Future<RestResponse<dynamic>> execute(
    RestRequest request, {
    required Decoder<dynamic> decoder,
    CancelToken? cancelToken,
  }) async =>
      response;

  @override
  Future<void> close() async {}
}
