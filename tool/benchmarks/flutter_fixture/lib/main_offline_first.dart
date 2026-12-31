import 'package:d_rocket_engine_sqlite/d_rocket_engine_sqlite.dart';
import 'package:flutter/material.dart';

import 'benchmark_app.dart';
import 'benchmark_model.dart';

void main() {
  final SqliteQueryProvider provider = SqliteQueryProvider.inMemory();
  final BenchmarkModel model = BenchmarkModel(
    id: 'benchmark',
    name: 'offline-first',
    timestamp: DateTime.now().toUtc(),
  );
  provider.execute(
    'CREATE TABLE benchmark_items (id TEXT, name TEXT, timestamp TEXT)',
  );
  provider.execute(
    'INSERT INTO benchmark_items (id, name, timestamp) VALUES (?, ?, ?)',
    <Object?>[model.id, model.name, model.timestamp.toIso8601String()],
  );
  final int rows = provider.select('SELECT id FROM benchmark_items').length;
  runApp(
    BenchmarkApp(
      profile: 'offline-first',
      details: '${model.id}:$rows',
    ),
  );
}
