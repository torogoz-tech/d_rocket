import 'diagnostic_category.dart';
import 'diagnostic_classification.dart';

/// Immutable, serializable record of one runtime diagnostic event.
class DiagnosticEvent {
  const DiagnosticEvent({
    this.id,
    this.correlationId,
    required this.category,
    required this.operation,
    required this.startedAt,
    this.finishedAt,
    this.duration,
    this.success,
    this.statusCode,
    this.error,
    this.classification,
    this.metadata = const <String, Object?>{},
  });

  final String? id;
  final String? correlationId;
  final DiagnosticCategory category;
  final String operation;
  final DateTime startedAt;
  final DateTime? finishedAt;
  final Duration? duration;
  final bool? success;
  final int? statusCode;
  final String? error;
  final DiagnosticClassification? classification;
  final Map<String, Object?> metadata;

  /// Rehydrates an event from a diagnostic session export.
  factory DiagnosticEvent.fromJson(Map<String, Object?> json) {
    final Object? rawCategory = json['category'];
    final DiagnosticCategory category = DiagnosticCategory.values.firstWhere(
      (DiagnosticCategory value) => value.name == rawCategory,
      orElse: () => DiagnosticCategory.operations,
    );
    final Object? rawMetadata = json['metadata'];
    final Object? rawClassification = json['classification'];
    return DiagnosticEvent(
      id: json['id'] as String?,
      correlationId: json['correlationId'] as String?,
      category: category,
      operation: json['operation'] as String? ?? 'unknown',
      startedAt: DateTime.parse(json['startedAt'] as String),
      finishedAt: json['finishedAt'] == null
          ? null
          : DateTime.parse(json['finishedAt'] as String),
      duration: json['durationMicros'] == null
          ? null
          : Duration(microseconds: json['durationMicros'] as int),
      success: json['success'] as bool?,
      statusCode: json['statusCode'] as int?,
      error: json['error'] as String?,
      classification: rawClassification is String
          ? DiagnosticClassification.values.firstWhere(
              (DiagnosticClassification value) =>
                  value.name == rawClassification,
              orElse: () => DiagnosticClassification.slow,
            )
          : null,
      metadata: rawMetadata is Map<Object?, Object?>
          ? <String, Object?>{
              for (final MapEntry<Object?, Object?> entry
                  in rawMetadata.entries)
                entry.key.toString(): entry.value,
            }
          : const <String, Object?>{},
    );
  }

  DiagnosticEvent copyWith({
    String? id,
    String? correlationId,
    DateTime? finishedAt,
    Map<String, Object?>? metadata,
    DiagnosticClassification? classification,
  }) {
    return DiagnosticEvent(
      id: id ?? this.id,
      correlationId: correlationId ?? this.correlationId,
      category: category,
      operation: operation,
      startedAt: startedAt,
      finishedAt: finishedAt ?? this.finishedAt,
      duration: duration,
      success: success,
      statusCode: statusCode,
      error: error,
      classification: classification ?? this.classification,
      metadata: metadata ?? this.metadata,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        if (id != null) 'id': id,
        if (correlationId != null) 'correlationId': correlationId,
        'category': category.name,
        'operation': operation,
        'startedAt': startedAt.toIso8601String(),
        if (finishedAt != null) 'finishedAt': finishedAt!.toIso8601String(),
        if (duration != null) 'durationMicros': duration!.inMicroseconds,
        if (success != null) 'success': success,
        if (statusCode != null) 'statusCode': statusCode,
        if (error != null) 'error': error,
        if (classification != null) 'classification': classification!.name,
        if (metadata.isNotEmpty) 'metadata': metadata,
      };
}
