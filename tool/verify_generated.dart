import 'dart:io';

import 'package:d_rocket/src/codegen/generated_output_validator.dart';

void main() {
  final Directory root = Directory.current;
  final List<String> failures = <String>[];
  _findStalePartFiles(root, failures);
  for (final FileSystemEntity entity in _generatedFiles(root)) {
    final File file = entity as File;
    final List<String> violations = GeneratedOutputValidator.findViolations(
      file.readAsStringSync(),
    );
    for (final String violation in violations) {
      failures.add('${file.path}: $violation');
    }
  }
  if (failures.isNotEmpty) {
    stderr.writeln('Generated output validation failed:');
    for (final String failure in failures) {
      stderr.writeln('- $failure');
    }
    exitCode = 1;
    return;
  }
  stdout.writeln('Generated Dart output is present, current and valid.');
}

void _findStalePartFiles(Directory root, List<String> failures) {
  final RegExp partDirective = RegExp(
    r'''^\s*part\s+['"]([^'"]+\.g\.dart)['"]''',
  );
  for (final FileSystemEntity entity in root.listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith('.dart')) continue;
    final List<String> segments = entity.path.replaceAll('\\', '/').split('/');
    if (segments.contains('.dart_tool') ||
        segments.contains('.git') ||
        segments.contains('build') ||
        entity.path.endsWith('.g.dart')) {
      continue;
    }
    final List<String> sourceLines = entity.readAsLinesSync();
    for (final String line in sourceLines) {
      final RegExpMatch? match = partDirective.firstMatch(line);
      if (match == null) continue;
      final File generated = File(
        '${entity.parent.path}${Platform.pathSeparator}${match.group(1)}',
      );
      if (!generated.existsSync()) {
        failures
            .add('${entity.path}: missing generated part ${match.group(1)}');
        continue;
      }
      if (generated.lastModifiedSync().isBefore(entity.lastModifiedSync())) {
        failures.add('${generated.path}: stale generated part');
      }
    }
  }
}

Iterable<FileSystemEntity> _generatedFiles(Directory root) sync* {
  for (final FileSystemEntity entity in root.listSync(recursive: true)) {
    final List<String> segments = entity.path.replaceAll('\\', '/').split('/');
    if (entity is File &&
        entity.path.endsWith('.g.dart') &&
        !segments.contains('.dart_tool') &&
        !segments.contains('.git') &&
        !segments.contains('build')) {
      yield entity;
    }
  }
}
