import 'dart:async';
import 'dart:developer' as developer;

import 'diagnostic_event.dart';
import 'diagnostic_exporter.dart';
import 'diagnostic_policy.dart';
import 'diagnostic_snapshot.dart';
import 'diagnostic_span.dart';
import 'diagnostic_span_exporter.dart';
import 'diagnostic_threshold_policy.dart';

/// Development diagnostics hub shared by all d_rocket layers.
class DrocketDiagnostics {
  DrocketDiagnostics._();

  static final DrocketDiagnostics instance = DrocketDiagnostics._();

  final StreamController<DiagnosticEvent> _controller =
      StreamController<DiagnosticEvent>.broadcast();
  final List<DiagnosticEvent> _events = <DiagnosticEvent>[];
  int _sequence = 0;

  bool enabled = false;
  bool publishToVmService = true;
  bool includeSensitiveData = false;
  int maxPayloadLength = 32768;
  int maxEvents = 500;
  DiagnosticPolicy diagnosticPolicy = const DiagnosticPolicy();
  DiagnosticThresholdPolicy diagnosticThresholds =
      const DiagnosticThresholdPolicy();
  final List<DiagnosticExporter> _exporters = <DiagnosticExporter>[];
  final List<DiagnosticSpanExporter> _spanExporters =
      <DiagnosticSpanExporter>[];

  Stream<DiagnosticEvent> get events => _controller.stream;
  List<DiagnosticEvent> get snapshot =>
      List<DiagnosticEvent>.unmodifiable(_events);

  /// Registers a vendor-neutral exporter for redacted events.
  void addExporter(DiagnosticExporter exporter) {
    if (!_exporters.contains(exporter)) _exporters.add(exporter);
  }

  /// Removes a previously registered exporter.
  void removeExporter(DiagnosticExporter exporter) {
    _exporters.remove(exporter);
  }

  /// Registers a vendor-neutral span exporter.
  void addSpanExporter(DiagnosticSpanExporter exporter) {
    if (!_spanExporters.contains(exporter)) _spanExporters.add(exporter);
  }

  /// Removes a previously registered span exporter.
  void removeSpanExporter(DiagnosticSpanExporter exporter) {
    _spanExporters.remove(exporter);
  }

  /// Captures the current bounded event buffer for support or replay tests.
  DiagnosticSnapshot exportSnapshot() => DiagnosticSnapshot(
        events: snapshot,
        enabled: enabled,
        includeSensitiveData: includeSensitiveData,
      );

  /// Replaces the bounded event buffer with a previously exported session.
  void importSnapshot(DiagnosticSnapshot value) {
    _events
      ..clear()
      ..addAll(value.events.take(maxEvents));
  }

  /// Executes an async LINQ operation inside a diagnostic context so a
  /// storage provider can distinguish generated LINQ SQL from direct SQL.
  Future<T> runLinq<T>(Future<T> Function() operation) {
    return runZoned(
      operation,
      zoneValues: <Object, Object?>{_linqZoneKey: true},
    );
  }

  bool get isLinqContext => Zone.current[_linqZoneKey] == true;

  /// Runs [operation] with a correlation id inherited by nested diagnostics.
  Future<T> runWithCorrelation<T>(
    String correlationId,
    Future<T> Function() operation,
  ) {
    return runZoned(
      operation,
      zoneValues: <Object, Object?>{_correlationZoneKey: correlationId},
    );
  }

  /// Correlation id of the current asynchronous operation, when present.
  String? get currentCorrelationId =>
      Zone.current[_correlationZoneKey] as String?;

  void configure({
    bool? enabled,
    bool? publishToVmService,
    bool? includeSensitiveData,
    int? maxPayloadLength,
    int? maxEvents,
    DiagnosticPolicy? diagnosticPolicy,
    DiagnosticThresholdPolicy? diagnosticThresholds,
  }) {
    if (enabled != null) this.enabled = enabled;
    if (publishToVmService != null) {
      this.publishToVmService = publishToVmService;
    }
    if (includeSensitiveData != null) {
      this.includeSensitiveData = includeSensitiveData;
    }
    if (maxPayloadLength != null) {
      if (maxPayloadLength < 1) {
        throw ArgumentError.value(
          maxPayloadLength,
          'maxPayloadLength',
          'must be positive',
        );
      }
      this.maxPayloadLength = maxPayloadLength;
    }
    if (maxEvents != null) {
      if (maxEvents < 1) {
        throw ArgumentError.value(maxEvents, 'maxEvents', 'must be positive');
      }
      this.maxEvents = maxEvents;
      _trim();
    }
    if (diagnosticPolicy != null) {
      this.diagnosticPolicy = diagnosticPolicy;
    }
    if (diagnosticThresholds != null) {
      this.diagnosticThresholds = diagnosticThresholds;
    }
  }

  void record(DiagnosticEvent event) {
    if (!enabled) return;
    final now = DateTime.now();
    final normalized = event.copyWith(
      id: event.id ??
          '${event.startedAt.microsecondsSinceEpoch}-${_sequence++}',
      correlationId: event.correlationId ?? currentCorrelationId,
      finishedAt: event.finishedAt ??
          (event.duration == null ? now : event.startedAt.add(event.duration!)),
      classification:
          event.classification ?? diagnosticThresholds.classify(event),
    );
    final DiagnosticEvent safeEvent = includeSensitiveData
        ? normalized
        : normalized.copyWith(
            metadata: _safeMetadata(normalized.metadata),
          );
    _events.add(safeEvent);
    _trim();
    _controller.add(safeEvent);
    for (final DiagnosticExporter exporter
        in List<DiagnosticExporter>.of(_exporters)) {
      unawaited(exporter.export(safeEvent).catchError((Object _) {}));
    }
    final DiagnosticSpan span = DiagnosticSpan.fromEvent(safeEvent);
    for (final DiagnosticSpanExporter exporter
        in List<DiagnosticSpanExporter>.of(_spanExporters)) {
      unawaited(exporter.export(span).catchError((Object _) {}));
    }
    if (publishToVmService) {
      developer.postEvent('d_rocket.diagnostic', safeEvent.toJson());
    }
  }

  void clear() => _events.clear();

  void dispose() {
    _controller.close();
  }

  void _trim() {
    final int overflow = _events.length - maxEvents;
    if (overflow > 0) _events.removeRange(0, overflow);
  }

  Map<String, Object?> _safeMetadata(Map<String, Object?> metadata) {
    final Object? redacted = diagnosticPolicy.redactMetadata(metadata);
    if (redacted is Map<String, Object?>) return redacted;
    return <String, Object?>{};
  }

  static const Symbol _linqZoneKey = #drocketLinqContext;
  static const Symbol _correlationZoneKey = #drocketCorrelationId;
}
