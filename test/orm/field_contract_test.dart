import 'dart:convert';
import 'package:d_rocket_engine_sqlite/d_rocket_engine_sqlite.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

import '../fixtures/field_api.dart';
import '../fixtures/field_page.dart';
import '../fixtures/field_row.dart';

void main() {
  const row = {'id': 'a', 'active': true, 'optional': null};
  setUp(() {
    Serializer.reset();
    registerFieldRowSerializer();
    registerFieldPageSerializer();
    registerFieldRowEntityMeta();
  });
  test('root list decoding respects registered types and converters', () {
    expect(Serializer.fromDynamic<List<FieldRow>>([row]).single.id, 'a');
    expect(Serializer.fromDynamic<List<FieldRow>>([]), isEmpty);
    Serializer.registerConverter<List<FieldRow>>(
        JsonConverter(fromJson: (_) => [], toJson: (_) => []));
    expect(Serializer.fromDynamic<List<FieldRow>>([row]), isEmpty);
    Serializer.reset();
    expect(() => Serializer.fromDynamic<List<FieldRow>>([row]),
        throwsArgumentError);
  });
  test('nested model lists encode through the generated item serializer', () {
    final data = {
      'rows': [row]
    };
    final page = Serializer.fromDynamic<FieldPage>(data);
    expect(page.toJson(), data);
    expect(jsonDecode(Serializer.toJson(page)), data);
  });
  test('SQLite bool reader handles bool, 0, 1, and nullable values', () {
    final meta = EntityRegistry.metaFor(FieldRow);
    final provider = SqliteQueryProvider.inMemory();
    addTearDown(provider.dispose);
    provider.execute(meta.createTableDdl());
    provider.execute(
        'INSERT INTO FieldRows (id,active,optional) VALUES (?,1,NULL), (?,0,1)',
        ['a', 'b']);
    final rows = provider
        .select('SELECT * FROM FieldRows ORDER BY id')
        .map(meta.fromRow!)
        .cast<FieldRow>()
        .toList();
    expect(rows.first.active, isTrue);
    expect(rows.first.optional, isNull);
    expect(rows.last.active, isFalse);
    expect(rows.last.optional, isTrue);
    expect((meta.fromRow!(row) as FieldRow).active, isTrue);
    expect(() => meta.fromRow!({...row, 'active': 2}), throwsFormatException);
  });
  test('future and cached stream preserve missing vs explicit cursor',
      () async {
    final urls = <Uri>[];
    final cache = RestQueryCache();
    addTearDown(cache.dispose);
    final transport = MockClient((request) async {
      urls.add(request.url);
      return http.Response(jsonEncode([row]), 200,
          headers: {'content-type': 'application/json'});
    });
    addTearDown(transport.close);
    final api = createFieldApi(
        config: RestClientConfig(
            client: HttpPackageClient(client: transport), queryCache: cache));
    expect((await api.rows(null)).single.active, isTrue);
    expect((await api.watch(null).first).single.active, isTrue);
    expect((await api.rows('a+b')).single.active, isTrue);
    expect(urls.map((u) => u.queryParameters['after']), [null, null, 'a+b']);
  });
}
