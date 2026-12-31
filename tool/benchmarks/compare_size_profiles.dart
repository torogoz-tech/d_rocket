import 'dart:io';

import 'size_attribution.dart';
import 'size_attribution_summary.dart';

const List<String> _profiles = <String>[
  'minimal',
  'offline-first',
  'full-stack',
];

void main(List<String> arguments) {
  if (arguments.length != 2) {
    stderr.writeln(
      'Usage: dart run tool/benchmarks/compare_size_profiles.dart '
      '<candidate-output> <baseline-output>',
    );
    exitCode = 64;
    return;
  }
  final Directory candidate = Directory(arguments[0]);
  final Directory baseline = Directory(arguments[1]);
  final List<String> failures = <String>[];
  stdout.writeln('profile,artifact,candidateBytes,baselineBytes,deltaBytes');
  for (final String profile in _profiles) {
    _compareAttribution(
      profile,
      candidate,
      baseline,
      failures,
    );
    for (final String artifact in <String>[
      'app-release.aab',
      'app-arm64-v8a-release.apk',
    ]) {
      final File candidateFile = File('${candidate.path}/$profile/$artifact');
      final File baselineFile = File('${baseline.path}/$profile/$artifact');
      if (!candidateFile.existsSync()) {
        failures.add('missing candidate artifact: ${candidateFile.path}');
        continue;
      }
      if (!baselineFile.existsSync()) {
        failures.add('missing baseline artifact: ${baselineFile.path}');
        continue;
      }
      final int candidateBytes = candidateFile.lengthSync();
      final int baselineBytes = baselineFile.lengthSync();
      stdout.writeln(
        '$profile,$artifact,$candidateBytes,$baselineBytes,'
        '${candidateBytes - baselineBytes}',
      );
    }
  }
  if (failures.isNotEmpty) {
    stderr.writeln('Size comparison failed:');
    for (final String failure in failures) {
      stderr.writeln('- $failure');
    }
    exitCode = 1;
  }
}

void _compareAttribution(
  String profile,
  Directory candidate,
  Directory baseline,
  List<String> failures,
) {
  final File candidateReport = File(
    '${candidate.path}/$profile/android-size-attribution.json',
  );
  final File baselineReport = File(
    '${baseline.path}/$profile/android-size-attribution.json',
  );
  if (!candidateReport.existsSync()) {
    failures
        .add('missing candidate App Size attribution: ${candidateReport.path}');
  }
  if (!baselineReport.existsSync()) {
    failures
        .add('missing baseline App Size attribution: ${baselineReport.path}');
  }
  if (!candidateReport.existsSync() || !baselineReport.existsSync()) return;

  try {
    final SizeAttributionSummary candidateSummary =
        summarizeSizeAttribution(candidateReport.readAsStringSync());
    final SizeAttributionSummary baselineSummary =
        summarizeSizeAttribution(baselineReport.readAsStringSync());
    final Set<String> categories = <String>{
      ...candidateSummary.bytesByCategory.keys,
      ...baselineSummary.bytesByCategory.keys,
    };
    for (final String category in categories) {
      final int candidateBytes =
          candidateSummary.bytesByCategory[category] ?? 0;
      final int baselineBytes = baselineSummary.bytesByCategory[category] ?? 0;
      stdout.writeln(
        '$profile,attribution-$category,$candidateBytes,$baselineBytes,'
        '${candidateBytes - baselineBytes}',
      );
    }
  } on FormatException catch (error) {
    failures.add('App Size attribution for $profile is invalid: $error');
  }
}
