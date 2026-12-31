import 'dart:io';

import 'ios_archive_metadata.dart';

const List<String> _profiles = <String>[
  'minimal',
  'offline-first',
  'full-stack',
];

void main(List<String> arguments) {
  if (arguments.length != 2) {
    stderr.writeln(
      'Usage: dart run tool/benchmarks/compare_ios_archives.dart '
      '<candidate-output> <baseline-output>',
    );
    exitCode = 64;
    return;
  }
  final List<String> failures = <String>[];
  stdout.writeln('profile,candidateBytes,baselineBytes,deltaBytes');
  for (final String profile in _profiles) {
    final File candidateMetadata = File(
      '${arguments[0]}/$profile/archive-file-metadata.tsv',
    );
    final File baselineMetadata = File(
      '${arguments[1]}/$profile/archive-file-metadata.tsv',
    );
    final int candidateBytes = readIosArchiveBytes(candidateMetadata, failures);
    final int baselineBytes = readIosArchiveBytes(baselineMetadata, failures);
    if (candidateBytes == 0 || baselineBytes == 0) continue;
    stdout.writeln(
      '$profile,$candidateBytes,$baselineBytes,${candidateBytes - baselineBytes}',
    );
  }
  if (failures.isNotEmpty) {
    stderr.writeln('iOS archive comparison failed:');
    for (final String failure in failures) {
      stderr.writeln('- $failure');
    }
    exitCode = 1;
  }
}
