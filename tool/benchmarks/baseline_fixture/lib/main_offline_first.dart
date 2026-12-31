import 'package:flutter/material.dart';
import 'package:sqlite3/sqlite3.dart';

import 'benchmark_app.dart';
import 'benchmark_model.dart';

void main() {
  final Database database = sqlite3.openInMemory();
  final BenchmarkModel model = BenchmarkModel(
    id: 'benchmark',
    name: 'offline-first',
    timestamp: DateTime.now().toUtc(),
  );
  database.execute(
    'CREATE TABLE benchmark_items (id TEXT, name TEXT, timestamp TEXT)',
  );
  database.execute(
    'INSERT INTO benchmark_items (id, name, timestamp) VALUES (?, ?, ?)',
    <Object?>[model.id, model.name, model.timestamp.toIso8601String()],
  );
  final int rows = database.select('SELECT id FROM benchmark_items').length;
  database.close();
  runApp(BenchmarkApp(profile: 'offline-first', details: '${model.id}:$rows'));
}
