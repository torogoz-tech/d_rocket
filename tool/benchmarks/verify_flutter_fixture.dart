import 'dart:io';

const List<String> _targets = <String>[
  'lib/main_minimal.dart',
  'lib/main_offline_first.dart',
  'lib/main_full_stack.dart',
];

void main() {
  final Directory root = Directory('tool/benchmarks/flutter_fixture');
  final List<String> failures = <String>[];
  final File model = File('${root.path}/lib/benchmark_model.dart');
  if (!model.existsSync()) failures.add('missing shared benchmark model');
  for (final String target in _targets) {
    final File file = File('${root.path}/$target');
    if (!file.existsSync()) {
      failures.add('missing target: $target');
      continue;
    }
    if (!file.readAsStringSync().contains("import 'benchmark_app.dart';")) {
      failures.add('$target does not use benchmark_app.dart');
    }
  }
  if (!File('${root.path}/pubspec.yaml').existsSync()) {
    failures.add('missing fixture pubspec.yaml');
  }
  if (failures.isNotEmpty) {
    stderr.writeln('Flutter benchmark fixture validation failed:');
    for (final String failure in failures) {
      stderr.writeln('- $failure');
    }
    exitCode = 1;
    return;
  }
  stdout.writeln(
    'Flutter benchmark fixture declares three profiles using one annotated model.',
  );
}
