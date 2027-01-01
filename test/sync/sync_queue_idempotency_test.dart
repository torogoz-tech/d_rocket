import 'package:test/test.dart';

import '../_helpers.dart';

void main() {
  setUp(dRocketSqlite);
  tearDown(EngineRegistry.resetForTest);

  test('bounded batches replay mixed operations by priority from storage',
      () async {
    final db = await Db.inMemory();
    addTearDown(db.close);
    final queue = db.context.queueStore!;
    for (final id in ['a', 'b', 'c']) {
      await queue.enqueue(SyncChange(
        tableName: id == 'b' ? 'items' : 'books',
        pk: id,
        type: id == 'b' ? SyncChangeType.delete : SyncChangeType.upsert,
        payload: id == 'b' ? null : {'id': id},
        version: 1,
        changeId: id,
        priority: id == 'b' ? SyncPriority.high : SyncPriority.normal,
      ));
    }
    final sync = InMemorySyncProvider();
    await expectLater(
        db.context.syncAsync(sync, clientId: 'device', maxBatchSize: 0),
        throwsRangeError);
    await db.context.syncAsync(sync, clientId: 'device', maxBatchSize: 2);
    expect(sync.pushLog.single.changes.map((c) => c.changeId), ['b', 'a']);
    expect(sync.pushLog.single.changes.first.priority.value,
        SyncPriority.high.value);
    expect((await queue.loadAll()).single.changeId, 'c');
    await db.context.syncAsync(sync, clientId: 'device', maxBatchSize: 2);
    expect(sync.pushLog.last.changes.single.changeId, 'c');
    expect(await db.pendingSyncChanges(), isEmpty);
  });

  test('an explicit queue limit refuses new work without evicting old work',
      () async {
    final provider = SqliteQueryProvider.inMemory();
    addTearDown(provider.disposeAsync);
    final queue = SyncQueueStore(provider: provider, maxQueueSize: 1);
    const change = SyncChange(
        tableName: 'items',
        pk: '1',
        type: SyncChangeType.delete,
        payload: null,
        version: 1,
        changeId: 'first');
    await queue.enqueue(change);
    await expectLater(queue.enqueue(change), throwsStateError);
    expect((await queue.loadAll()).single.changeId, 'first');
  });

  test(
      'partial results accept only unique successes and support legacy envelopes',
      () {
    final sent = [
      for (final id in ['a', 'b', 'c', 'd', 'e'])
        SyncChange(
            tableName: 'items',
            pk: id,
            type: SyncChangeType.delete,
            payload: null,
            version: 1,
            changeId: id)
    ];
    const legacy = SyncEnvelope(clientId: 'client', since: 0, changes: []);
    expect(SyncEnvelope.fromJson(legacy.toJson()).acknowledged(sent), sent);
    final json = legacy.toJson();
    json['results'] = [];
    expect(SyncEnvelope.fromJson(json).acknowledged(sent), isEmpty);
    final rows = [
      {'changeId': 'a', 'status': 'synchronized'},
      {'changeId': 'b', 'status': 'alreadySynchronized'},
      {'changeId': 'c', 'status': 'retryable'},
      {'changeId': 'd', 'status': 'unknown'},
    ];
    json['results'] = rows;
    final partial = SyncEnvelope.fromJson(json);
    expect(partial.toJson(), json);
    expect(partial.acknowledged(sent), sent.take(2));
    expect(partial.acknowledged([sent.first, sent.first]), isEmpty);
    rows.add(rows.first);
    expect(() => SyncEnvelope.fromJson(json), throwsFormatException);
    json['results'] = null;
    expect(() => SyncEnvelope.fromJson(json), throwsFormatException);
  });

  test('persistent queue preserves idempotency key after rehydration',
      () async {
    final SqliteQueryProvider provider = SqliteQueryProvider.inMemory();
    try {
      final SyncQueueStore firstStore = SyncQueueStore(provider: provider);
      await firstStore.enqueue(
        const SyncChange(
          tableName: 'accounts',
          pk: '42',
          type: SyncChangeType.upsert,
          payload: <String, Object?>{'balance': 10},
          version: 7,
          changeId: 'mutation-42-v7',
        ),
      );

      final SyncQueueStore reopenedStore = SyncQueueStore(provider: provider);
      final List<SyncChange> restored = await reopenedStore.loadAll();

      expect(restored, hasLength(1));
      expect(restored.single.changeId, 'mutation-42-v7');
      expect(restored.single.idempotencyKey, 'mutation-42-v7');
    } finally {
      await provider.disposeAsync();
    }
  });

  test('existing queue schema is upgraded with change_id', () async {
    final SqliteQueryProvider provider = SqliteQueryProvider.inMemory();
    try {
      provider.execute('''
        CREATE TABLE d_rocket_sync_queue (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          table_name TEXT NOT NULL,
          pk TEXT NOT NULL,
          change_type TEXT NOT NULL,
          payload_json TEXT,
          version INTEGER NOT NULL,
          created_at INTEGER NOT NULL
        )
      ''');

      final SyncQueueStore store = SyncQueueStore(provider: provider);
      await store.enqueue(
        const SyncChange(
          tableName: 'accounts',
          pk: '7',
          type: SyncChangeType.delete,
          payload: null,
          version: 8,
          changeId: 'delete-7-v8',
        ),
      );

      final List<SyncChange> restored = await store.loadAll();
      expect(restored.single.changeId, 'delete-7-v8');
      final List<Map<String, Object?>> columns = provider.select(
        'PRAGMA table_info(d_rocket_sync_queue)',
      );
      expect(
        columns.map((Map<String, Object?> row) => row['name']),
        contains('change_id'),
      );
    } finally {
      await provider.disposeAsync();
    }
  });
}
