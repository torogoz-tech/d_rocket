import 'dart:convert';

import 'package:flutter/material.dart';

import 'benchmark_app.dart';
import 'benchmark_model.dart';

void main() {
  final BenchmarkModel model = BenchmarkModel(
    id: 'benchmark',
    name: 'minimal',
    timestamp: DateTime.now().toUtc(),
  );
  final Map<String, Object?> json = model.toJson();
  final BenchmarkModel restored = BenchmarkModel.fromJson(json);
  runApp(
    BenchmarkApp(
      profile: 'minimal',
      details: '${restored.id}:${jsonEncode(json).length}',
    ),
  );
}
