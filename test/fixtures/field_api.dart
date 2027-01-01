import 'package:d_rocket/d_rocket.dart';

import 'field_row.dart';

part 'field_api.d_rocket_rest_client.g.dart';

@RestClient(baseUrl: 'https://example.invalid')
abstract class FieldApi {
  @HttpGet('/rows')
  Future<List<FieldRow>> rows(@Query('after') String? after);

  @HttpGet('/rows')
  @QueryCache(tags: ['rows'])
  Stream<List<FieldRow>> watch(@Query('after') String? after);
}
