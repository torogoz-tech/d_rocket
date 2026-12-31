import 'dart:async';

import '../diagnostics/diagnostic_category.dart';
import '../diagnostics/diagnostic_event.dart';
import '../diagnostics/drocket_diagnostics.dart';
import 'health_check.dart';
import 'health_report.dart';
import 'health_snapshot.dart';
import 'health_status.dart';

/// Coordinates named readiness probes without coupling them to an engine.
class HealthRegistry {
  /// Creates a registry with an optional per-probe timeout.
  HealthRegistry({
    this.timeout,
    DateTime Function()? clock,
    DrocketDiagnostics? diagnostics,
  })  : _clock = clock ?? (() => DateTime.now().toUtc()),
        _diagnostics = diagnostics;

  final Duration? timeout;
  final DateTime Function() _clock;
  final DrocketDiagnostics? _diagnostics;
  final Map<String, HealthCheck> _checks = <String, HealthCheck>{};

  /// Registers or replaces a probe with the same name.
  void register(HealthCheck check) {
    if (check.name.trim().isEmpty) {
      throw ArgumentError.value(check.name, 'check.name', 'must not be empty');
    }
    _checks[check.name] = check;
  }

  /// Removes a named probe and reports whether it existed.
  bool unregister(String name) => _checks.remove(name) != null;

  /// Runs all probes in registration order and aggregates their status.
  Future<HealthSnapshot> check() async {
    final List<HealthReport> reports = <HealthReport>[];
    for (final HealthCheck probe in _checks.values) {
      final DateTime startedAt = _clock();
      final HealthReport report = await _run(probe);
      reports.add(report);
      _diagnostics?.record(
        DiagnosticEvent(
          category: DiagnosticCategory.operations,
          operation: 'health.${report.name}',
          startedAt: startedAt,
          duration: _clock().difference(startedAt),
          success: report.status == HealthStatus.healthy,
          error: report.status == HealthStatus.healthy ? null : report.message,
          metadata: <String, Object?>{'status': report.status.name},
        ),
      );
    }
    return HealthSnapshot(reports: reports, checkedAt: _clock());
  }

  Future<HealthReport> _run(HealthCheck check) async {
    final Future<HealthReport> operation = check.run();
    final Duration? limit = timeout;
    if (limit == null) return operation;
    try {
      return await operation.timeout(limit);
    } on TimeoutException {
      return HealthReport(
        name: check.name,
        status: HealthStatus.unhealthy,
        checkedAt: _clock(),
        message: 'Health probe timed out after ${limit.inMilliseconds}ms',
      );
    }
  }
}
