import 'health_report.dart';
import 'health_status.dart';

/// Named asynchronous readiness probe.
class HealthCheck {
  const HealthCheck({required this.name, required this.probe});

  final String name;
  final Future<HealthReport> Function() probe;

  Future<HealthReport> run() async {
    try {
      return await probe();
    } on Object catch (error) {
      return HealthReport(
        name: name,
        status: HealthStatus.unhealthy,
        checkedAt: DateTime.now().toUtc(),
        message: error.toString(),
      );
    }
  }
}
