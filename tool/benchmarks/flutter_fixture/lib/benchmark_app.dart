import 'package:flutter/material.dart';

class BenchmarkApp extends StatelessWidget {
  const BenchmarkApp({required this.profile, this.details = '', super.key});

  final String profile;
  final String details;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'd_rocket benchmark',
      home: Scaffold(
        appBar: AppBar(title: const Text('d_rocket benchmark')),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Text(profile),
              if (details.isNotEmpty) Text(details),
            ],
          ),
        ),
      ),
    );
  }
}
