import 'dart:async';
import 'dart:convert';

import 'package:d_rocket_engine_sqlite/d_rocket_engine_sqlite.dart';
import 'package:test/test.dart';

import 'platform_proof_api.dart';
import 'platform_proof_http_client.dart';
import 'platform_proof_model.dart';
import 'platform_proof_sse_connection.dart';
import 'platform_proof_status.dart';

void main() {
  final DateTime timestamp = DateTime.utc(2026, 12, 9, 12);
  final Map<String, Object?> payload = <String, Object?>{
    'id': 'proof-1',
    'name': 'Platform proof',
    'status': 'active',
    'timestamp': timestamp.toIso8601String(),
    'amount': 12.5,
  };

  setUp(() {
    EntityRegistry.reset();
    registerPlatformProofModelSerializer();
    registerPlatformProofModelEntityMeta();
    dRest.useDefaults();
  });

  test('one annotated model round-trips through JSON', () {
    final PlatformProofModel value = PlatformProofModelFromJson(payload);

    expect(value.status, PlatformProofStatus.active);
    expect(value.timestamp, timestamp);
    expect(value.amount, 12.5);
    expect(value.toJson()['status'], 'active');
  });

  test('REST screen uses the generated contract and resource state', () async {
    final PlatformProofHttpClient http = PlatformProofHttpClient(payload);
    final PlatformProofApi api = createPlatformProofApi(
      config: RestClientConfig(client: http),
    );
    final ResourceController<PlatformProofModel> resource = ResourceController(
      loader: (_) => api.getItem('proof-1'),
    );
    addTearDown(resource.dispose);

    await resource.load();

    expect(resource.state.value?.id, 'proof-1');
    expect(resource.state.status, ResourceStatus.data);
    expect(http.requests, 1);
  });

  test('offline-first screen persists the same model in SQLite', () {
    final SqliteQueryProvider provider = SqliteQueryProvider.inMemory();
    addTearDown(provider.dispose);
    final EntityMeta meta = EntityRegistry.metaFor(PlatformProofModel);
    provider.execute(meta.createTableDdl());
    final PlatformProofModel value = PlatformProofModelFromJson(payload);
    final List<ColumnMeta> columns = meta.columns;
    provider.execute(
      'INSERT INTO ${meta.tableName} '
      '(${columns.map((column) => column.sqlName).join(', ')}) '
      'VALUES (${List<String>.filled(columns.length, '?').join(', ')})',
      columns.map((column) => meta.readColumn!(value, column)).toList(),
    );

    final Map<String, Object?> row = Map<String, Object?>.from(
      provider.select('SELECT * FROM ${meta.tableName}').single as Map,
    );
    final PlatformProofModel restored =
        meta.fromRow!(row) as PlatformProofModel;
    expect(restored.id, value.id);
    expect(restored.timestamp, timestamp);
    expect(restored.amount, 12.5);
  });

  test('form screen maps an RFC 9457 field error to the model field', () {
    final PlatformProofModelForm form = PlatformProofModelForm(
      initialId: 'proof-1',
      initialName: '',
      initialStatus: PlatformProofStatus.active,
      initialTimestamp: timestamp,
      initialAmount: 12.5,
    );
    final RestHttpException error = RestHttpException(
      statusCode: 422,
      request: const RestRequest(method: 'POST', path: '/items'),
      errorBody: <String, Object?>{
        'type': 'https://example.test/problems/validation',
        'title': 'Validation failed',
        'status': 422,
        'errors': <String, Object?>{
          'name': <Object?>['The name is required.'],
        },
      },
    );

    form.applyRestError(error);

    expect(form.name.errors.single.message, 'The name is required.');
    expect(form.state.isValid, isFalse);
  });

  test('realtime screen receives the same model through SSE', () async {
    final PlatformProofSseConnection connection = PlatformProofSseConnection();
    final SseReconnector reconnector = SseReconnector(
      factory: () => connection,
      url: Uri.parse('https://example.test/events'),
      initialBackoff: Duration.zero,
    );
    final RealtimeResourceController<PlatformProofModel> resource =
        RealtimeResourceController<PlatformProofModel>(
      events: () => reconnector.events.map(
        (event) => PlatformProofModelFromJson(
          Map<String, Object?>.from(jsonDecode(event.data) as Map),
        ),
      ),
    );
    addTearDown(() async {
      await resource.dispose();
      await reconnector.dispose();
      await connection.dispose();
    });

    await reconnector.start();
    await resource.start();
    connection.controller.add(
      SseEvent(data: jsonEncode(payload), id: 'event-1'),
    );
    await Future<void>.delayed(Duration.zero);

    expect(resource.state.value?.id, 'proof-1');
    expect(resource.state.status, ResourceStatus.connected);
  });

  test('stateful operation exposes cancellation without stale completion',
      () async {
    final Completer<PlatformProofModel> pending =
        Completer<PlatformProofModel>();
    final ResourceController<PlatformProofModel> resource = ResourceController(
      loader: (_) => pending.future,
    );
    addTearDown(resource.dispose);

    final Future<ResourceState<PlatformProofModel>> operation = resource.load();
    await Future<void>.delayed(Duration.zero);
    await resource.cancel();
    pending.complete(PlatformProofModelFromJson(payload));
    await operation;

    expect(resource.state.status, ResourceStatus.cancelled);
    expect(resource.state.value, isNull);
  });
}
