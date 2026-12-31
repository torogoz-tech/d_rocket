import 'package:flutter/material.dart';

class BenchmarkApp extends StatelessWidget {
  const BenchmarkApp({required this.profile, this.details = '', super.key});

  final String profile;
  final String details;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'baseline benchmark',
        home: Scaffold(
          appBar: AppBar(title: const Text('baseline benchmark')),
          body: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[Text(profile), Text(details)],
            ),
          ),
        ),
      );
}
