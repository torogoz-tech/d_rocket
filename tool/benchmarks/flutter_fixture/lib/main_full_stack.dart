import 'package:d_rocket/d_rocket.dart';
import 'package:d_rocket_engine_mobile/d_rocket_engine_mobile.dart';
import 'package:d_rocket_flutter/d_rocket_flutter.dart';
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
  final ResourceController<BenchmarkModel> controller = ResourceController(
    loader: (_) async => model,
  );
  final ConnectivityState connectivity =
      ConnectivityPlusNetworkState.fromResults(const <ConnectivityResult>[]);
  runApp(
    DrocketResourceBuilder<BenchmarkModel>(
      controller: controller,
      builder: (_, __) => BenchmarkApp(
        profile: 'full-stack',
        details: '${model.id}:${connectivity.isOnline}',
      ),
    ),
  );
}
