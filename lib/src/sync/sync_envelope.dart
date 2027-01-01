import 'sync_change.dart';

/// A batch of [SyncChange]s.
///
/// `clientId` identifies the local context (so the
/// server can echo back changes for OTHER clients
/// to receive). `since` is the last watermark we
/// saw (so the server knows what to send back).
class SyncEnvelope {
  const SyncEnvelope({
    required this.clientId,
    required this.since,
    required this.changes,
    this.results,
  });

  /// Unique client id (e.g. a UUID assigned to the
  /// device on first launch).
  final String clientId;

  /// Last watermark we synced (0 if first sync).
  final int since;

  /// Batch of changes.
  final List<SyncChange> changes;

  /// Per-operation server outcomes keyed by the transmitted idempotency key.
  /// A missing field indicates legacy all-or-nothing acknowledgement.
  /// An empty map acknowledges nothing.
  final Map<String, String>? results;

  /// Selects only unambiguous, explicitly accepted operations.
  List<SyncChange> acknowledged(List<SyncChange> sent) {
    final outcomes = results;
    if (outcomes == null) return sent;
    final keys = <String>{};
    final duplicates = <String>{};
    for (final change in sent) {
      if (!keys.add(change.idempotencyKey)) {
        duplicates.add(change.idempotencyKey);
      }
    }
    return sent.where((change) {
      final key = change.idempotencyKey;
      final status = outcomes[key];
      return !duplicates.contains(key) &&
          (status == 'synchronized' || status == 'alreadySynchronized');
    }).toList(growable: false);
  }

  /// JSON serialisation.
  Map<String, Object?> toJson() => <String, Object?>{
        'clientId': clientId,
        'since': since,
        'changes': <Object?>[for (final SyncChange c in changes) c.toJson()],
        if (results != null)
          'results': [
            for (final entry in results!.entries)
              {'changeId': entry.key, 'status': entry.value},
          ],
      };

  /// Inverse of [toJson].
  static SyncEnvelope fromJson(Map<String, Object?> json) {
    final List<Object?> raw = json['changes']! as List<Object?>;
    Map<String, String>? results;
    if (json.containsKey('results')) {
      final rows = json['results'];
      if (rows is! List) throw const FormatException('Invalid sync results');
      results = {};
      for (final row in rows) {
        if (row is! Map) throw const FormatException('Invalid sync result');
        final key = row['changeId'];
        final status = row['status'];
        if (key is! String ||
            key.isEmpty ||
            status is! String ||
            results.containsKey(key)) {
          throw const FormatException('Invalid or duplicate sync result');
        }
        results[key] = status;
      }
    }
    return SyncEnvelope(
      results: results,
      clientId: json['clientId']! as String,
      since: json['since']! as int,
      changes: <SyncChange>[
        for (final Object? c in raw)
          SyncChange.fromJson(c! as Map<String, Object?>),
      ],
    );
  }
}
