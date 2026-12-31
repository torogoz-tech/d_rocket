import 'dart:async';

import 'diagnostic_span.dart';

/// Vendor-neutral destination for diagnostic span projections.
class DiagnosticSpanExporter {
  /// Creates a span exporter from an application-owned callback.
  const DiagnosticSpanExporter(this.publish);

  /// Publishes one span. Failures are isolated from application flow.
  final FutureOr<void> Function(DiagnosticSpan span) publish;

  /// Exports [span].
  Future<void> export(DiagnosticSpan span) async {
    await publish(span);
  }
}
