import 'diagnostic_category.dart';
import 'diagnostic_classification.dart';
import 'diagnostic_event.dart';

/// Classifies operations that exceed explicit application-owned thresholds.
class DiagnosticThresholdPolicy {
  /// Creates a threshold policy. A null threshold disables that rule.
  const DiagnosticThresholdPolicy({
    this.slowRequest,
    this.slowQuery,
    this.stalledSync,
    this.reconnectLoopAttempts,
  });

  /// Maximum normal duration for REST events.
  final Duration? slowRequest;

  /// Maximum normal duration for database events.
  final Duration? slowQuery;

  /// Maximum duration for sync events before they are stalled.
  final Duration? stalledSync;

  /// Attempt number at which a realtime reconnect is a loop.
  final int? reconnectLoopAttempts;

  /// Returns the first applicable classification.
  DiagnosticClassification? classify(DiagnosticEvent event) {
    final int? attempt = _integer(event.metadata['attempt']);
    if (event.category == DiagnosticCategory.realtime &&
        reconnectLoopAttempts != null &&
        attempt != null &&
        attempt >= reconnectLoopAttempts!) {
      return DiagnosticClassification.reconnectLoop;
    }
    if (event.category == DiagnosticCategory.sync &&
        _exceeds(event.duration, stalledSync)) {
      return DiagnosticClassification.stalled;
    }
    final Duration? limit = switch (event.category) {
      DiagnosticCategory.rest => slowRequest,
      DiagnosticCategory.database => slowQuery,
      _ => null,
    };
    return _exceeds(event.duration, limit)
        ? DiagnosticClassification.slow
        : null;
  }

  static bool _exceeds(Duration? value, Duration? limit) =>
      value != null && limit != null && value > limit;

  static int? _integer(Object? value) => value is int
      ? value
      : value is num
          ? value.toInt()
          : int.tryParse(value?.toString() ?? '');
}
