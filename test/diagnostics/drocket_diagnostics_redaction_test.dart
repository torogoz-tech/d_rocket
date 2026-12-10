import 'package:d_rocket/d_rocket.dart';
import 'package:test/test.dart';

void main() {
  test('diagnostics redact sensitive metadata before publication', () {
    final DrocketDiagnostics diagnostics = DrocketDiagnostics.instance;
    diagnostics.clear();
    diagnostics.configure(
      enabled: true,
      publishToVmService: false,
      includeSensitiveData: false,
    );
    addTearDown(() {
      diagnostics.clear();
      diagnostics.configure(enabled: false);
    });

    diagnostics.record(
      DiagnosticEvent(
        category: DiagnosticCategory.rest,
        operation: 'GET',
        startedAt: DateTime.now(),
        metadata: <String, Object?>{
          'request': <String, Object?>{'access_token': 'secret'},
        },
      ),
    );

    expect(
      diagnostics.snapshot.single.metadata,
      <String, Object?>{
        'request': <String, Object?>{'access_token': '<redacted>'},
      },
    );
  });
}
