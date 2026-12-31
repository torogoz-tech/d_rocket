import 'package:d_rocket/d_rocket.dart';

import 'platform_proof_model.dart';

part 'platform_proof_api.d_rocket_rest_client.g.dart';

@RestClient(baseUrl: 'https://example.test')
abstract class PlatformProofApi {
  @HttpGet('/items/{id}')
  Future<PlatformProofModel> getItem(@Path('id') String id);
}
