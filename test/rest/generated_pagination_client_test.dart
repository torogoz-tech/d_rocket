import 'package:d_rocket/d_rocket.dart';
import 'package:test/test.dart';

import '../fixtures/paginated_client_fixture.dart';
import '../fixtures/pagination_response.dart';

void main() {
  test('generated page client preserves RFC 8288 Link headers', () async {
    registerPaginationResponseSerializer();
    final PaginatedClientFixture client = createPaginatedClientFixture(
      config: RestClientConfig(client: _PaginatedResponseClient()),
    );

    final RestPage<PaginationResponse> page = await client.listItems();

    expect(page.items.single.total, 42);
    expect(page.nextLink, Uri.parse('https://example.test/items?page=2'));
    expect(page.hasMore, isTrue);
  });
}

class _PaginatedResponseClient implements HttpClient {
  @override
  Future<RestResponse<dynamic>> execute(
    RestRequest request, {
    required Decoder<dynamic> decoder,
    CancelToken? cancelToken,
  }) async {
    return RestResponse<dynamic>(
      statusCode: 200,
      headers: <String, String>{
        'Link': '<https://example.test/items?page=2>; rel="next"',
      },
      body: <String, dynamic>{
        'items': <Map<String, dynamic>>[
          <String, dynamic>{'total': 42},
        ],
      },
      rawBody: '{"items":[{"total":42}]}',
      request: request,
    );
  }

  @override
  Future<void> close() async {}
}
