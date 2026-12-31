import 'package:d_rocket/d_rocket.dart';
import 'package:test/test.dart';

void main() {
  test('classifies slow operations from category-specific thresholds', () {
    final DiagnosticThresholdPolicy policy = DiagnosticThresholdPolicy(
      slowRequest: const Duration(milliseconds: 100),
      slowQuery: const Duration(milliseconds: 50),
      stalledSync: const Duration(seconds: 2),
      reconnectLoopAttempts: 3,
    );

    expect(
      policy.classify(
        DiagnosticEvent(
          category: DiagnosticCategory.rest,
          operation: 'GET /accounts',
          startedAt: DateTime.utc(2026, 1, 1),
          duration: const Duration(milliseconds: 101),
        ),
      ),
      DiagnosticClassification.slow,
    );
    expect(
      policy.classify(
        DiagnosticEvent(
          category: DiagnosticCategory.database,
          operation: 'SELECT accounts',
          startedAt: DateTime.utc(2026, 1, 1),
          duration: const Duration(milliseconds: 51),
        ),
      ),
      DiagnosticClassification.slow,
    );
  });

  test('classifies stalled sync and reconnect loops deterministically', () {
    const DiagnosticThresholdPolicy policy = DiagnosticThresholdPolicy(
      stalledSync: Duration(seconds: 2),
      reconnectLoopAttempts: 3,
    );

    expect(
      policy.classify(
        DiagnosticEvent(
          category: DiagnosticCategory.sync,
          operation: 'sync.apply',
          startedAt: DateTime.utc(2026, 1, 1),
          duration: const Duration(seconds: 3),
        ),
      ),
      DiagnosticClassification.stalled,
    );
    expect(
      policy.classify(
        DiagnosticEvent(
          category: DiagnosticCategory.realtime,
          operation: 'reconnect',
          startedAt: DateTime.utc(2026, 1, 1),
          metadata: const <String, Object?>{'attempt': 3},
        ),
      ),
      DiagnosticClassification.reconnectLoop,
    );
  });

  test('diagnostics records the computed classification', () {
    final DrocketDiagnostics diagnostics = DrocketDiagnostics.instance;
    diagnostics.configure(
      enabled: true,
      diagnosticThresholds: const DiagnosticThresholdPolicy(
        slowRequest: Duration(milliseconds: 10),
      ),
    );
    diagnostics.clear();
    addTearDown(() {
      diagnostics.configure(
        enabled: false,
        diagnosticThresholds: const DiagnosticThresholdPolicy(),
      );
      diagnostics.clear();
    });

    diagnostics.record(
      DiagnosticEvent(
        category: DiagnosticCategory.rest,
        operation: 'GET /slow',
        startedAt: DateTime.utc(2026, 1, 1),
        duration: const Duration(milliseconds: 11),
      ),
    );

    expect(
      diagnostics.snapshot.single.classification,
      DiagnosticClassification.slow,
    );
    expect(
      diagnostics.snapshot.single.toJson()['classification'],
      'slow',
    );
  });
}
