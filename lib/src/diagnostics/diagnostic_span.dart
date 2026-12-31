import 'diagnostic_event.dart';
import 'diagnostic_span_status.dart';

/// Vendor-neutral span projection for OpenTelemetry-style exporters.
class DiagnosticSpan {
  /// Creates a span projection.
  const DiagnosticSpan({
    required this.name,
    required this.traceId,
    required this.spanId,
    required this.startedAt,
    this.duration,
    required this.status,
    this.attributes = const <String, Object?>{},
  });

  /// Creates a span from a redacted diagnostic event.
  factory DiagnosticSpan.fromEvent(DiagnosticEvent event) {
    final DiagnosticSpanStatus status = event.success == true
        ? DiagnosticSpanStatus.ok
        : event.success == false || event.error != null
            ? DiagnosticSpanStatus.error
            : DiagnosticSpanStatus.unset;
    return DiagnosticSpan(
      name: event.operation,
      traceId:
          event.correlationId ?? event.id ?? event.startedAt.toIso8601String(),
      spanId: event.id ?? event.startedAt.microsecondsSinceEpoch.toString(),
      startedAt: event.startedAt,
      duration: event.duration,
      status: status,
      attributes: event.metadata,
    );
  }

  /// Span name.
  final String name;

  /// Correlation or trace identifier.
  final String traceId;

  /// Unique identifier for this span.
  final String spanId;

  /// Start timestamp.
  final DateTime startedAt;

  /// Elapsed duration.
  final Duration? duration;

  /// Completion status.
  final DiagnosticSpanStatus status;

  /// Already-redacted span attributes.
  final Map<String, Object?> attributes;

  /// Converts this span to an exporter-friendly JSON map.
  Map<String, Object?> toJson() => <String, Object?>{
        'name': name,
        'traceId': traceId,
        'spanId': spanId,
        'startedAt': startedAt.toIso8601String(),
        if (duration != null) 'durationMicros': duration!.inMicroseconds,
        'status': status.name,
        if (attributes.isNotEmpty) 'attributes': attributes,
      };
}
