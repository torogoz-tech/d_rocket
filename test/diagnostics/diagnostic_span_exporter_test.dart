import 'dart:async';

import 'package:d_rocket/d_rocket.dart';
import 'package:test/test.dart';

void main() {
  test('exports a vendor-neutral span derived from a diagnostic event',
      () async {
    final DrocketDiagnostics diagnostics = DrocketDiagnostics.instance;
    diagnostics.configure(enabled: true);
    diagnostics.clear();
    final List<DiagnosticSpan> spans = <DiagnosticSpan>[];
    final DiagnosticSpanExporter exporter = DiagnosticSpanExporter(
      (DiagnosticSpan span) => spans.add(span),
    );
    diagnostics.addSpanExporter(exporter);
    addTearDown(() {
      diagnostics.removeSpanExporter(exporter);
      diagnostics.configure(enabled: false);
      diagnostics.clear();
    });

    diagnostics.record(
      DiagnosticEvent(
        id: 'event-1',
        correlationId: 'trace-1',
        category: DiagnosticCategory.rest,
        operation: 'GET /accounts',
        startedAt: DateTime.utc(2026, 1, 1),
        duration: const Duration(milliseconds: 4),
        success: true,
        metadata: const <String, Object?>{'http.method': 'GET'},
      ),
    );
    await Future<void>.delayed(Duration.zero);

    expect(spans, hasLength(1));
    expect(spans.single.name, 'GET /accounts');
    expect(spans.single.traceId, 'trace-1');
    expect(spans.single.spanId, 'event-1');
    expect(spans.single.status, DiagnosticSpanStatus.ok);
    expect(spans.single.attributes['http.method'], 'GET');
    expect(spans.single.toJson()['traceId'], 'trace-1');
  });

  test('span exporter failures do not affect the application', () async {
    final DrocketDiagnostics diagnostics = DrocketDiagnostics.instance;
    diagnostics.configure(enabled: true);
    diagnostics.clear();
    final DiagnosticSpanExporter exporter = DiagnosticSpanExporter(
      (DiagnosticSpan _) => throw StateError('collector unavailable'),
    );
    diagnostics.addSpanExporter(exporter);
    addTearDown(() {
      diagnostics.removeSpanExporter(exporter);
      diagnostics.configure(enabled: false);
      diagnostics.clear();
    });

    diagnostics.record(
      DiagnosticEvent(
        category: DiagnosticCategory.database,
        operation: 'SELECT 1',
        startedAt: DateTime.utc(2026, 1, 1),
      ),
    );
    await Future<void>.delayed(Duration.zero);

    expect(diagnostics.snapshot, hasLength(1));
  });
}
