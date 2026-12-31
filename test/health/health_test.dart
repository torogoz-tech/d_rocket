import 'package:d_rocket/d_rocket.dart';
import 'package:test/test.dart';

void main() {
  test('aggregates engine readiness and contains probe failures', () async {
    final HealthReport healthy = await const HealthCheck(
      name: 'sqlite',
      probe: _healthyProbe,
    ).run();
    final HealthReport unhealthy = await const HealthCheck(
      name: 'realtime',
      probe: _failingProbe,
    ).run();
    final HealthSnapshot snapshot = HealthSnapshot(
      reports: <HealthReport>[healthy, unhealthy],
      checkedAt: DateTime.now().toUtc(),
    );

    expect(healthy.status, HealthStatus.healthy);
    expect(unhealthy.status, HealthStatus.unhealthy);
    expect(snapshot.status, HealthStatus.unhealthy);
    expect(snapshot.toJson()['reports'], hasLength(2));
  });
}

Future<HealthReport> _healthyProbe() async => HealthReport(
      name: 'sqlite',
      status: HealthStatus.healthy,
      checkedAt: DateTime.now().toUtc(),
    );

Future<HealthReport> _failingProbe() async =>
    throw StateError('connection unavailable');
