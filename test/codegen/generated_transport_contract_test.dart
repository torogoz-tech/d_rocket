import 'package:test/test.dart';
import 'package:d_rocket/d_rocket.dart';

import 'package:d_rocket/d_rocket_registry.g.dart';

void main() {
  test('generated registry exposes REST and sync transport contracts', () {
    final List<TransportContract> contracts = getDrocketTransportContracts();

    expect(
      contracts.map((TransportContract contract) => contract.name),
      containsAll(<String>['IntegrationVehicleApi', 'SyncEnvelope']),
    );
    final TransportContract rest = contracts.firstWhere(
      (TransportContract contract) => contract.name == 'IntegrationVehicleApi',
    );
    expect(rest.kind, TransportContractKind.rest);
    expect(rest.schema['operations'], isA<List<Object?>>());
  });
}
