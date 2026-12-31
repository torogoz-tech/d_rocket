import 'package:d_rocket/d_rocket.dart';
import 'package:test/test.dart';

void main() {
  test('one correlation context is inherited by every data-layer event',
      () async {
    final DrocketDiagnostics diagnostics = DrocketDiagnostics.instance;
    diagnostics.clear();
    diagnostics.configure(enabled: true, publishToVmService: false);

    await diagnostics.runWithCorrelation('operation-cross-layer', () async {
      for (final DiagnosticCategory category in <DiagnosticCategory>[
        DiagnosticCategory.rest,
        DiagnosticCategory.database,
        DiagnosticCategory.sync,
        DiagnosticCategory.realtime,
        DiagnosticCategory.state,
      ]) {
        diagnostics.record(
          DiagnosticEvent(
            category: category,
            operation: '${category.name}.operation',
            startedAt: DateTime.utc(2026, 12, 9),
            metadata: const <String, Object?>{
              'access_token': 'must-not-leak',
            },
          ),
        );
      }
    });

    final List<DiagnosticEvent> events = diagnostics.snapshot;
    expect(events, hasLength(5));
    expect(
      events.map((DiagnosticEvent event) => event.correlationId),
      everyElement('operation-cross-layer'),
    );
    expect(
      events.every(
        (DiagnosticEvent event) =>
            event.metadata['access_token'] == '<redacted>',
      ),
      isTrue,
    );
    diagnostics.clear();
  });
}
