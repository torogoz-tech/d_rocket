import 'package:d_rocket/d_rocket.dart';
import 'package:test/test.dart';

import '../support/noop_http_client.dart';

void main() {
  test('resolves headers immediately before each sync request', () async {
    final List<Map<String, String>> seen = <Map<String, String>>[];
    final RestSyncProvider provider = RestSyncProvider(
      baseUrl: 'https://example.test',
      client: NoopHttpClient(onExecute: (RestRequest request) async {
        seen.add(request.headers);
        return RestResponse<dynamic>(
          statusCode: 200,
          headers: const <String, String>{},
          body: <String, Object?>{
            'clientId': 'server',
            'since': 1,
            'changes': <Object?>[],
          },
          rawBody: '{"clientId":"server","since":1,"changes":[]}',
          request: request,
        );
      }),
      headersProvider: () => <String, String>{
        'Authorization': 'Bearer current',
      },
    );

    await provider.syncAsync(
      const SyncEnvelope(
        clientId: 'client-1',
        since: 0,
        changes: <SyncChange>[],
      ),
    );

    expect(seen.single['Authorization'], 'Bearer current');
  });
}
