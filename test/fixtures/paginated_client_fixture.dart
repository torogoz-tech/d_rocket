import 'package:d_rocket/d_rocket.dart';

import 'pagination_response.dart';

part 'paginated_client_fixture.d_rocket_rest_client.g.dart';

@RestClient(baseUrl: 'https://example.test')
abstract class PaginatedClientFixture {
  @HttpGet('/items')
  Future<RestPage<PaginationResponse>> listItems();
}
