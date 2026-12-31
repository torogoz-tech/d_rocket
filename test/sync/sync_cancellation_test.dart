import '../_helpers.dart';
import 'package:test/test.dart';

void main() {
  setUp(dRocketSqlite);
  tearDown(EngineRegistry.resetForTest);

  test('cancellation before sync prevents the provider call', () async {
    final _AlwaysFailingProvider provider = _AlwaysFailingProvider();
    final _SyncContext context = _SyncContext();
    final CancelToken token = CancelToken()..cancel('screen disposed');

    await expectLater(
      context.syncAsync(provider, clientId: 'client-1', cancelToken: token),
      throwsA(isA<SyncCancelledException>()),
    );
    expect(provider.calls, 0);
  });

  test('cancellation interrupts retry backoff', () async {
    final _AlwaysFailingProvider provider = _AlwaysFailingProvider();
    final _SyncContext context = _SyncContext();
    final CancelToken token = CancelToken();
    final Future<List<SyncChange>> operation = context.syncAsync(
      provider,
      clientId: 'client-1',
      cancelToken: token,
      retryPolicy: ExponentialBackoffRetryPolicy(
        maxAttempts: 5,
        baseDelay: Duration(seconds: 10),
        jitter: Duration.zero,
      ),
    );

    await Future<void>.delayed(const Duration(milliseconds: 10));
    token.cancel('user cancelled retry');
    await expectLater(operation, throwsA(isA<SyncCancelledException>()));
    expect(provider.calls, 1);
  });

  test('cancellation during pulling prevents local application', () async {
    final SqliteQueryProvider database = SqliteQueryProvider.inMemory();
    database.execute(
      'CREATE TABLE books (id INTEGER PRIMARY KEY, title TEXT NOT NULL)',
    );
    final InMemorySyncProvider provider = InMemorySyncProvider();
    provider.injectChange(
      const SyncChange(
        tableName: 'books',
        pk: '1',
        type: SyncChangeType.upsert,
        payload: <String, Object?>{'id': 1, 'title': 'remote'},
        version: 1,
      ),
    );
    final _SyncContext context = _SyncContext(database);
    final CancelToken token = CancelToken();

    await expectLater(
      context.syncAsync(
        provider,
        clientId: 'client-1',
        cancelToken: token,
        onProgress: (SyncProgress progress) {
          if (progress.phase == SyncPhase.pulling) {
            token.cancel('consumer left the screen');
          }
        },
      ),
      throwsA(isA<SyncCancelledException>()),
    );
    expect(await database.selectAsync('SELECT * FROM books'), isEmpty);
    await database.disposeAsync();
  });
}

class _AlwaysFailingProvider implements SyncProvider {
  int calls = 0;

  @override
  Future<SyncEnvelope> syncAsync(
    SyncEnvelope envelope, {
    CancelToken? cancelToken,
  }) async {
    calls++;
    throw StateError('temporary failure');
  }

  @override
  Future<int> currentWatermarkAsync({CancelToken? cancelToken}) async => 0;
}

class _SyncContext extends DbContext {
  _SyncContext([this.database]);

  final SqliteQueryProvider? database;

  @override
  AsyncQueryProvider? get asyncProvider => database;

  @override
  DbSet<T> createDbSet<T>(EntityMeta Function() metaAccessor) {
    throw UnsupportedError('Not used by cancellation tests');
  }
}
