import 'dart:async';

import 'package:d_rocket/d_rocket.dart';
import 'package:test/test.dart';

void main() {
  test('runs registered readiness probes and aggregates their reports',
      () async {
    final HealthRegistry registry = HealthRegistry(
      clock: () => DateTime.utc(2026, 1, 1),
    )
      ..register(
        const HealthCheck(
          name: 'sqlite',
          probe: _healthyProbe,
        ),
      )
      ..register(
        const HealthCheck(
          name: 'realtime',
          probe: _degradedProbe,
        ),
      );

    final HealthSnapshot snapshot = await registry.check();

    expect(snapshot.status, HealthStatus.degraded);
    expect(snapshot.checkedAt, DateTime.utc(2026, 1, 1));
    expect(snapshot.reports.map((HealthReport report) => report.name),
        <String>['sqlite', 'realtime']);
  });

  test('converts a probe timeout into an unhealthy report', () async {
    final HealthRegistry registry = HealthRegistry(
      timeout: const Duration(milliseconds: 5),
      clock: () => DateTime.utc(2026, 1, 1),
    )..register(
        const HealthCheck(
          name: 'sync',
          probe: _neverCompletes,
        ),
      );

    final HealthSnapshot snapshot = await registry.check();

    expect(snapshot.status, HealthStatus.unhealthy);
    expect(snapshot.reports.single.message, contains('timed out'));
  });

  test('replacing a named probe is deterministic', () async {
    final HealthRegistry registry = HealthRegistry()
      ..register(
        const HealthCheck(name: 'engine', probe: _failingProbe),
      )
      ..register(
        const HealthCheck(name: 'engine', probe: _healthyProbe),
      );

    final HealthSnapshot snapshot = await registry.check();

    expect(snapshot.reports, hasLength(1));
    expect(snapshot.reports.single.status, HealthStatus.healthy);
  });

  test('publishes probe outcomes to the diagnostics bridge when configured',
      () async {
    final DrocketDiagnostics diagnostics = DrocketDiagnostics.instance;
    diagnostics.configure(enabled: true);
    diagnostics.clear();
    addTearDown(() {
      diagnostics.configure(enabled: false);
      diagnostics.clear();
    });
    final HealthRegistry registry = HealthRegistry(diagnostics: diagnostics)
      ..register(const HealthCheck(name: 'sqlite', probe: _healthyProbe));

    await registry.check();

    expect(diagnostics.snapshot.single.operation, 'health.sqlite');
    expect(diagnostics.snapshot.single.category, DiagnosticCategory.operations);
    expect(diagnostics.snapshot.single.success, isTrue);
  });
}

Future<HealthReport> _healthyProbe() async => HealthReport(
      name: 'sqlite',
      status: HealthStatus.healthy,
      checkedAt: DateTime.now().toUtc(),
    );

Future<HealthReport> _degradedProbe() async => HealthReport(
      name: 'realtime',
      status: HealthStatus.degraded,
      checkedAt: DateTime.now().toUtc(),
    );

Future<HealthReport> _failingProbe() async => throw StateError('failed');

Future<HealthReport> _neverCompletes() => Completer<HealthReport>().future;
