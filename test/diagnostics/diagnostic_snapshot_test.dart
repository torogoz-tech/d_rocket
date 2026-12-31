import 'package:d_rocket/d_rocket.dart';
import 'package:test/test.dart';

void main() {
  test('diagnostic snapshots round-trip and replace the bounded buffer', () {
    final DrocketDiagnostics diagnostics = DrocketDiagnostics.instance;
    diagnostics.clear();
    diagnostics.configure(enabled: true, publishToVmService: false);
    diagnostics.record(
      DiagnosticEvent(
        category: DiagnosticCategory.rest,
        operation: 'request',
        startedAt: DateTime.utc(2026, 1, 1),
        success: true,
        metadata: const <String, Object?>{'secret': '<redacted>'},
      ),
    );

    final DiagnosticSnapshot snapshot = diagnostics.exportSnapshot();
    final DiagnosticSnapshot decoded = DiagnosticSnapshot.fromJson(
      snapshot.toJson(),
    );

    expect(decoded.events, hasLength(1));
    expect(decoded.events.single.category, DiagnosticCategory.rest);
    expect(decoded.events.single.operation, 'request');

    diagnostics.clear();
    diagnostics.importSnapshot(decoded);
    expect(diagnostics.snapshot, hasLength(1));
    diagnostics.clear();
  });
}
