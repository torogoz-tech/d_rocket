import 'package:test/test.dart';

import '../../tool/benchmarks/size_attribution.dart';

void main() {
  test('summarizes Flutter App Size attribution leaves by category', () {
    final summary = summarizeSizeAttribution('''
{
  "n": "Root",
  "value": 0,
  "children": [
    {"n": "package:flutter", "value": 10},
    {"n": "package:d_rocket", "value": 20},
    {"n": "package:d_rocket_3_benchmark_fixture", "value": 30},
    {"n": "assets", "value": 40}
  ]
}
''');

    expect(summary.bytesByCategory['flutter'], 10);
    expect(summary.bytesByCategory['d_rocket'], 20);
    expect(summary.bytesByCategory['application'], 30);
    expect(summary.bytesByCategory['resources'], 40);

    final baseline = summarizeSizeAttribution('''
{
  "n": "Root",
  "value": 0,
  "children": [
    {"n": "package:d_rocket_3_benchmark_baseline", "value": 50}
  ]
}
''');
    expect(baseline.bytesByCategory['application'], 50);
    expect(baseline.bytesByCategory['native'], 0);
  });

  test('does not double-count parent nodes', () {
    final summary = summarizeSizeAttribution('''
{
  "n": "Root",
  "value": 100,
  "children": [
    {"n": "package:d_rocket", "value": 100, "children": [
      {"n": "src", "value": 25}
    ]}
  ]
}
''');

    expect(summary.bytesByCategory['d_rocket'], 25);
  });

  test('rejects a non-App-Size JSON object', () {
    expect(
      () => summarizeSizeAttribution('{"version": 1}'),
      throwsFormatException,
    );
  });
}
