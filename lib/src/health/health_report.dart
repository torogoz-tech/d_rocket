import 'health_status.dart';

/// Serializable result of one engine, identity, sync or realtime probe.
class HealthReport {
  const HealthReport({
    required this.name,
    required this.status,
    required this.checkedAt,
    this.message,
    this.details = const <String, Object?>{},
  });

  final String name;
  final HealthStatus status;
  final DateTime checkedAt;
  final String? message;
  final Map<String, Object?> details;

  Map<String, Object?> toJson() => <String, Object?>{
        'name': name,
        'status': status.name,
        'checkedAt': checkedAt.toUtc().toIso8601String(),
        if (message != null) 'message': message,
        if (details.isNotEmpty) 'details': details,
      };
}
