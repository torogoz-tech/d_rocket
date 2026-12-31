import 'package:flutter/material.dart';
import 'package:d_rocket/d_rocket.dart';

import 'benchmark_app.dart';
import 'benchmark_model.dart';

void main() {
  final BenchmarkModel model = BenchmarkModel(
    id: 'benchmark',
    name: 'minimal',
    timestamp: DateTime.now().toUtc(),
  );
  final Map<String, dynamic> json = model.toJson();
  final String encoded = Serializer.encodeDynamic(json).toString();
  final BenchmarkModel restored = BenchmarkModelFromJson(json);
  runApp(
    BenchmarkApp(
      profile: 'minimal',
      details: '${restored.id}:${encoded.length}',
    ),
  );
}
