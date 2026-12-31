import 'health_report.dart';
import 'health_status.dart';

/// Aggregated readiness result for a set of named probes.
class HealthSnapshot {
  const HealthSnapshot({required this.reports, required this.checkedAt});

  final List<HealthReport> reports;
  final DateTime checkedAt;

  HealthStatus get status {
    if (reports.any(
        (HealthReport report) => report.status == HealthStatus.unhealthy)) {
      return HealthStatus.unhealthy;
    }
    if (reports
        .any((HealthReport report) => report.status == HealthStatus.degraded)) {
      return HealthStatus.degraded;
    }
    if (reports
        .any((HealthReport report) => report.status == HealthStatus.unknown)) {
      return HealthStatus.unknown;
    }
    return HealthStatus.healthy;
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'status': status.name,
        'checkedAt': checkedAt.toUtc().toIso8601String(),
        'reports':
            reports.map((HealthReport report) => report.toJson()).toList(),
      };
}
