import 'dart:async';

import 'package:d_rocket/d_rocket.dart';
import 'package:test/test.dart';

void main() {
  test('exports redacted events and isolates exporter failures', () async {
    final DrocketDiagnostics diagnostics = DrocketDiagnostics.instance;
    diagnostics.configure(enabled: true, includeSensitiveData: false);
    diagnostics.clear();
    final List<DiagnosticEvent> received = <DiagnosticEvent>[];
    final DiagnosticExporter exporter = DiagnosticExporter(
      (DiagnosticEvent event) {
        received.add(event);
        throw StateError('exporter unavailable');
      },
    );
    diagnostics.addExporter(exporter);
    addTearDown(() {
      diagnostics.removeExporter(exporter);
      diagnostics.configure(enabled: false);
    });

    diagnostics.record(
      DiagnosticEvent(
        category: DiagnosticCategory.rest,
        operation: 'request',
        startedAt: DateTime.now(),
        metadata: <String, Object?>{
          'headers': <String, String>{'Authorization': 'Bearer secret'},
        },
      ),
    );
    await Future<void>.delayed(Duration.zero);

    expect(received.single.metadata['headers'], <String, String>{
      'Authorization': '<redacted>',
    });
  });
}
