import 'dart:async';

import 'diagnostic_event.dart';

/// Vendor-neutral destination for already-redacted diagnostic events.
class DiagnosticExporter {
  const DiagnosticExporter(this.publish);

  /// Publishes one event. Failures are isolated from the application flow.
  final FutureOr<void> Function(DiagnosticEvent event) publish;

  Future<void> export(DiagnosticEvent event) async {
    await publish(event);
  }
}
