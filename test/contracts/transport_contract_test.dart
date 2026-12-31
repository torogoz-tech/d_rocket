import 'package:d_rocket/d_rocket.dart';
import 'package:test/test.dart';

void main() {
  test('transport contracts round-trip with a stable JSON shape', () {
    const TransportContract contract = TransportContract(
      name: 'CatalogApi',
      kind: TransportContractKind.rest,
      version: '3',
      schema: <String, Object?>{
        'operations': <Object?>[
          <String, Object?>{'name': 'list', 'method': 'GET', 'path': '/items'},
        ],
      },
    );

    final TransportContract restored =
        TransportContract.fromJson(contract.toJson());

    expect(restored.name, contract.name);
    expect(restored.kind, TransportContractKind.rest);
    expect(restored.version, contract.version);
    expect(restored.schema, contract.schema);
    expect(restored.fingerprint, contract.fingerprint);
    expect(contract.fingerprint, hasLength(64));
  });

  test('sync contract describes the framework envelope', () {
    final TransportContract contract = TransportContract.sync(version: '3');

    expect(contract.name, 'SyncEnvelope');
    expect(contract.kind, TransportContractKind.sync);
    expect(contract.schema['since'], 'integer');
    expect(contract.schema['changes'], 'array');
  });
}
