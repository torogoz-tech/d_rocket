import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';

import 'benchmark_app.dart';
import 'benchmark_model.dart';

void main() {
  final BenchmarkModel model = BenchmarkModel(
    id: 'benchmark',
    name: 'full-stack',
    timestamp: DateTime.now().toUtc(),
  );
  final List<ConnectivityResult> transports = const <ConnectivityResult>[];
  runApp(
    BenchmarkApp(
      profile: 'full-stack',
      details: '${model.id}:${transports.length}',
    ),
  );
}
