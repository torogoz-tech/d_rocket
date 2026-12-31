import 'package:d_rocket/d_rocket.dart';

part 'cancel_client_fixture.d_rocket_rest_client.g.dart';

@RestClient(baseUrl: 'https://cancel.example')
abstract class CancelClientFixture {
  @HttpGet('/reports')
  Future<dynamic> load(
    @Cancel() CancelToken? cancelToken,
    @Progress() RestTransferProgressCallback? onProgress,
  );
}
