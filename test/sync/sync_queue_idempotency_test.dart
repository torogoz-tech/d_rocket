import 'package:test/test.dart';

import '../_helpers.dart';

void main() {
  setUp(dRocketSqlite);
  tearDown(EngineRegistry.resetForTest);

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
