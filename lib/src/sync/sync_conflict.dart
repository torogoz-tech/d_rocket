import 'sync_change.dart';

/// A deterministic record of one remote change that merged with a local row.
class SyncConflict {
  /// Creates a conflict result.
  const SyncConflict({
    required this.change,
    required this.localRow,
    required this.remotePayload,
    required this.appliedRow,
  });

  /// The remote change that encountered the local row.
  final SyncChange change;

  /// The local row before resolution.
  final Map<String, Object?> localRow;

  /// The remote payload before resolution.
  final Map<String, Object?> remotePayload;

  /// The row written after the configured resolver ran.
  final Map<String, Object?> appliedRow;
}
