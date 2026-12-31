import 'package:d_rocket/d_rocket.dart';
import 'package:test/test.dart';

void main() {
  test('nested diagnostics inherit the async correlation id', () async {
    final DrocketDiagnostics diagnostics = DrocketDiagnostics.instance;
    diagnostics.clear();
    diagnostics.configure(enabled: true, publishToVmService: false);

    await diagnostics.runWithCorrelation('operation-42', () async {
      diagnostics.record(
        DiagnosticEvent(
          category: DiagnosticCategory.rest,
          operation: 'request',
          startedAt: DateTime.utc(2026, 1, 1),
        ),
      );
      expect(diagnostics.currentCorrelationId, 'operation-42');
    });

    expect(diagnostics.snapshot.single.correlationId, 'operation-42');
    diagnostics.clear();
  });
}
