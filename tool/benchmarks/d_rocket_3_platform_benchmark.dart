import 'dart:async';
import 'dart:convert' as convert;
import 'dart:io';

import 'package:d_rocket_engine_sqlite/d_rocket_engine_sqlite.dart';

import 'benchmark_sse_connection.dart';

/// Measures core operations and emits machine-readable JSON.
///
/// This is intentionally a workload harness, not a claim that one framework
/// is universally faster. Binary size, battery and device resource results are
/// collected by the Flutter release scripts documented next to this file.
Future<void> main(List<String> arguments) async {
  final int iterations = int.tryParse(arguments.firstOrNull ?? '') ?? 1000;
  final Map<String, Object?> rest = await _measureRest(iterations);
  final Map<String, Object?> sqlite = await _measureSqlite(iterations);
  final Map<String, Object?> form = await _measureForm();
  final Map<String, Object?> realtime = await _measureRealtime();
  final Map<String, Object?> state = await _measureStateCancellation();
  final Map<String, Object?> result = <String, Object?>{
    'schema': 'd_rocket.benchmark.v2',
    'package': 'd_rocket',
    'sdk': Platform.version,
    'platform': Platform.operatingSystem,
    'iterations': iterations,
    'scenarios': <String, Object?>{
      'rest': rest,
      'sqlite': sqlite,
      'form': form,
      'realtime': realtime,
      'stateCancellation': state,
    },
    'note':
        'Use identical workload, build mode and environment for every baseline. This harness does not measure battery or binary size.',
  };
  stdout.writeln(const convert.JsonEncoder.withIndent('  ').convert(result));
}

Future<Map<String, Object?>> _measureRest(int iterations) async {
  final Stopwatch stopwatch = Stopwatch()..start();
  final RestQueryCache cache = RestQueryCache();
  var loads = 0;
  final Stream<int> stream = cache.watch<int>(
    key: 'benchmark:account',
    tags: const <String>['account'],
    loader: () async {
      loads++;
      return 42;
    },
  );
  final Future<void> firstValue = stream.first.then<void>((int _) {});
  await firstValue;
  await cache.invalidate(const <String>['account']);
  for (var index = 0; index < iterations; index++) {
    Serializer.encodeDynamic(<String, Object?>{'value': index});
  }
  await cache.clear();
  stopwatch.stop();
  return <String, Object?>{
    'elapsedMicros': stopwatch.elapsedMicroseconds,
    'loads': loads,
    'cacheInvalidations': 1,
  };
}

Future<Map<String, Object?>> _measureSqlite(int iterations) async {
  final Stopwatch stopwatch = Stopwatch()..start();
  final SqliteQueryProvider provider = SqliteQueryProvider.inMemory();
  try {
    provider.execute('CREATE TABLE benchmark_items (id INTEGER, value TEXT)');
    for (var index = 0; index < iterations; index++) {
      provider.execute(
        'INSERT INTO benchmark_items (id, value) VALUES (?, ?)',
        <Object?>[index, 'value-$index'],
      );
    }
    final List<Object?> rows = provider.select(
      'SELECT id, value FROM benchmark_items ORDER BY id',
    );
    stopwatch.stop();
    return <String, Object?>{
      'elapsedMicros': stopwatch.elapsedMicroseconds,
      'rows': rows.length,
    };
  } finally {
    provider.dispose();
  }
}

Future<Map<String, Object?>> _measureForm() async {
  final Stopwatch stopwatch = Stopwatch()..start();
  final FormFieldState<Object?> name = FormFieldState<Object?>();
  final FormState<Map<String, Object?>> form = FormState<Map<String, Object?>>(
    fields: <String, FormFieldState<Object?>>{'name': name},
    builder: () => <String, Object?>{'name': name.value},
  );
  form.applyFieldErrors(<String, List<String>>{
    'name': <String>['The name is required.'],
  });
  final bool invalid = !form.isValid;
  await form.dispose();
  stopwatch.stop();
  return <String, Object?>{
    'elapsedMicros': stopwatch.elapsedMicroseconds,
    'backendErrorsMapped': name.errors.length,
    'invalid': invalid,
  };
}

Future<Map<String, Object?>> _measureRealtime() async {
  final Stopwatch stopwatch = Stopwatch()..start();
  final BenchmarkSseConnection connection = BenchmarkSseConnection();
  final SseReconnector reconnector = SseReconnector(
    factory: () => connection,
    url: Uri.parse('https://benchmark.invalid/events'),
    initialBackoff: Duration.zero,
  );
  try {
    final Future<SseEvent> received = reconnector.events.first;
    await reconnector.start();
    connection.controller.add(const SseEvent(data: '{"value":42}', id: '1'));
    await received;
    stopwatch.stop();
    return <String, Object?>{
      'elapsedMicros': stopwatch.elapsedMicroseconds,
      'events': 1,
      'transport': 'sse',
    };
  } finally {
    await reconnector.dispose();
  }
}

Future<Map<String, Object?>> _measureStateCancellation() async {
  final Stopwatch stopwatch = Stopwatch()..start();
  final Completer<void> pending = Completer<void>();
  final ResourceController<void> resource = ResourceController<void>(
    loader: (ResourceCancellation cancellation) async {
      await Future.any<void>(<Future<void>>[
        pending.future,
        cancellation.cancelled,
      ]);
      cancellation.throwIfCancelled();
    },
  );
  try {
    final Future<ResourceState<void>> operation = resource.load();
    await Future<void>.delayed(Duration.zero);
    await resource.cancel();
    await operation;
    stopwatch.stop();
    return <String, Object?>{
      'elapsedMicros': stopwatch.elapsedMicroseconds,
      'status': resource.state.status.name,
      'staleCompletionRejected':
          resource.state.status == ResourceStatus.cancelled,
    };
  } finally {
    pending.complete();
    await resource.dispose();
  }
}
