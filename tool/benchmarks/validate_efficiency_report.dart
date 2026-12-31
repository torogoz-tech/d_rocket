import 'dart:convert';
import 'dart:io';

/// Validates a release efficiency report without interpreting its result.
///
/// The validator rejects missing physical-device provenance, debug builds,
/// fewer than three samples and mismatched build metadata. It never turns a
/// synthetic Dart benchmark into a battery or size claim.
Future<void> main(List<String> arguments) async {
  if (arguments.length != 1) {
    stderr.writeln(
      'Usage: dart run tool/benchmarks/validate_efficiency_report.dart '
      '<report.json>',
    );
    exitCode = 64;
    return;
  }
  final File file = File(arguments.single);
  if (!file.existsSync()) {
    stderr.writeln('Report does not exist: ${file.path}');
    exitCode = 66;
    return;
  }

  final Object? decoded;
  try {
    decoded = jsonDecode(await file.readAsString());
  } on FormatException catch (error) {
    stderr.writeln('Report is not valid JSON: $error');
    exitCode = 65;
    return;
  }
  final List<String> errors = validateEfficiencyReport(
    decoded,
    artifactDirectory: file.parent,
  );
  if (errors.isNotEmpty) {
    for (final String error in errors) {
      stderr.writeln('ERROR: $error');
    }
    exitCode = 1;
    return;
  }
  stdout.writeln('Efficiency report is valid: ${file.path}');
}

/// Returns deterministic validation errors for a decoded report.
List<String> validateEfficiencyReport(
  Object? decoded, {
  Directory? artifactDirectory,
}) {
  final List<String> errors = <String>[];
  if (decoded is! Map) {
    return <String>['The report root must be a JSON object.'];
  }
  final Map<Object?, Object?> report = decoded;
  if (report['schema'] != 'd_rocket.efficiency-report.v2') {
    errors.add('schema must be d_rocket.efficiency-report.v2.');
  }
  for (final String key in <String>[
    'scenario',
    'baseline',
    'candidate',
    'workload',
    'profiles',
  ]) {
    if (!report.containsKey(key)) errors.add('Missing top-level field: $key.');
  }
  _validateBuild(errors, report['baseline'], 'baseline');
  _validateBuild(errors, report['candidate'], 'candidate');
  final Object? baseline = report['baseline'];
  final Object? candidate = report['candidate'];
  if (baseline is Map && candidate is Map) {
    for (final String key in <String>[
      'dart',
      'flutter',
      'os',
      'device',
      'buildMode',
      'architectures',
      'assetsHash',
    ]) {
      if (baseline[key] != null &&
          candidate[key] != null &&
          jsonEncode(baseline[key]) != jsonEncode(candidate[key])) {
        errors.add('baseline and candidate differ in $key.');
      }
    }
  }
  _validateWorkload(errors, report['workload']);
  _validateProfiles(
    errors,
    report['profiles'],
    artifactDirectory: artifactDirectory,
  );
  final Object? measurements = report['measurements'];
  if (measurements is Map) {
    for (final MapEntry<Object?, Object?> entry in measurements.entries) {
      _validateMeasurement(errors, entry.value, '${entry.key}');
    }
  }
  return errors;
}

void _validateProfiles(
  List<String> errors,
  Object? value, {
  Directory? artifactDirectory,
}) {
  if (value is! List) {
    errors.add('profiles must be an array.');
    return;
  }
  const Set<String> expected = <String>{
    'minimal-android',
    'offline-first-android',
    'full-stack-android',
    'minimal-ios',
    'offline-first-ios',
    'full-stack-ios',
  };
  final Set<String> names = <String>{};
  for (final Object? item in value) {
    if (item is! Map) {
      errors.add('Each profiles entry must be an object.');
      continue;
    }
    final String? name = item['name'] is String ? item['name'] as String : null;
    if (name == null || name.isEmpty) {
      errors.add('Each profile requires a non-empty name.');
    } else {
      names.add(name);
    }
    if (item['platform'] != 'android' && item['platform'] != 'ios') {
      errors.add('Profile ${name ?? '<unknown>'} must target Android or iOS.');
    }
    _validateArtifacts(
      errors,
      item['artifacts'],
      name,
      artifactDirectory: artifactDirectory,
    );
    _validateProfileMeasurements(errors, item['measurements'], name);
  }
  for (final String name in expected) {
    if (!names.contains(name)) errors.add('Missing required profile: $name.');
  }
}

void _validateArtifacts(
  List<String> errors,
  Object? value,
  String? profileName, {
  Directory? artifactDirectory,
}) {
  final String label = 'Profile ${profileName ?? '<unknown>'}.artifacts';
  if (value is! Map) {
    errors.add('$label must be an object.');
    return;
  }
  for (final String key in <String>[
    'baselineArtifact',
    'candidateArtifact',
    'attributionReport',
    'artifactSha256',
  ]) {
    final Object? artifact = value[key];
    if (artifact is! String || artifact.trim().isEmpty) {
      errors.add('$label.$key must be a non-empty string.');
    }
  }
  final Object? attribution = value['attributionReport'];
  if (attribution is String && attribution.trim().isNotEmpty) {
    if (!attribution.toLowerCase().endsWith('.json')) {
      errors.add('$label.attributionReport must reference a JSON report.');
    } else if (artifactDirectory != null) {
      final File report = _resolveArtifact(artifactDirectory, attribution);
      if (!report.existsSync()) {
        errors.add(
          '$label.attributionReport does not exist: ${report.path}.',
        );
      } else {
        try {
          final Object? decoded = jsonDecode(report.readAsStringSync());
          if (decoded is! Map ||
              decoded['n'] is! String ||
              decoded['value'] is! num ||
              decoded['children'] is! List) {
            errors.add(
              '$label.attributionReport is not a Flutter App Size report.',
            );
          }
        } on FormatException {
          errors.add('$label.attributionReport is not valid JSON.');
        }
      }
    }
  }
}

File _resolveArtifact(Directory directory, String reference) {
  final Uri? uri = Uri.tryParse(reference);
  if (uri != null && uri.hasScheme && uri.scheme != 'file') {
    return File(reference);
  }
  if (uri != null && uri.scheme == 'file') {
    return File.fromUri(uri);
  }
  final File candidate = File(reference);
  return candidate.isAbsolute
      ? candidate
      : File('${directory.path}/$reference');
}

void _validateProfileMeasurements(
  List<String> errors,
  Object? value,
  String? profileName,
) {
  if (value is! Map) {
    errors.add(
        'Profile ${profileName ?? '<unknown>'}.measurements must be an object.');
    return;
  }
  for (final String key in <String>[
    'binaryBytes',
    'startupMs',
    'peakMemoryBytes',
    'cpuMs',
    'networkRequests',
    'backgroundWakeups',
    'batteryMah',
  ]) {
    if (!value.containsKey(key)) {
      errors.add('Profile ${profileName ?? '<unknown>'} is missing $key.');
    }
    _validateMeasurement(
        errors, value[key], '${profileName ?? '<unknown>'}.$key');
  }
}

void _validateBuild(List<String> errors, Object? value, String name) {
  if (value is! Map) {
    errors.add('$name must be a JSON object.');
    return;
  }
  for (final String key in <String>[
    'name',
    'commit',
    'dart',
    'flutter',
    'os',
    'device',
    'buildMode',
    'architectures',
  ]) {
    if (!value.containsKey(key)) errors.add('$name.$key is required.');
  }
  if (value['buildMode'] != 'release') {
    errors.add('$name.buildMode must be release.');
  }
  if (value['architectures'] is! List ||
      (value['architectures'] as List).isEmpty) {
    errors.add('$name.architectures must contain at least one architecture.');
  }
}

void _validateWorkload(List<String> errors, Object? value) {
  if (value is! Map) {
    errors.add('workload must be a JSON object.');
    return;
  }
  final num? duration = _number(value['durationSeconds']);
  final num? iterations = _number(value['iterations']);
  if (duration == null || duration <= 0) {
    errors.add('workload.durationSeconds must be greater than zero.');
  }
  if (iterations == null || iterations < 1 || iterations % 1 != 0) {
    errors.add('workload.iterations must be a positive integer.');
  }
}

void _validateMeasurement(List<String> errors, Object? value, String name) {
  if (value is! Map) {
    errors.add('measurements.$name must be a JSON object.');
    return;
  }
  for (final String key in <String>[
    'unit',
    'baseline',
    'candidate',
    'samples',
    'source',
  ]) {
    if (!value.containsKey(key)) {
      errors.add('measurements.$name.$key is required.');
    }
  }
  final num? baseline = _number(value['baseline']);
  final num? candidate = _number(value['candidate']);
  final num? samples = _number(value['samples']);
  if (baseline == null || baseline < 0) {
    errors.add('measurements.$name.baseline must be non-negative.');
  }
  if (candidate == null || candidate < 0) {
    errors.add('measurements.$name.candidate must be non-negative.');
  }
  if (samples == null || samples < 3 || samples % 1 != 0) {
    errors.add('measurements.$name.samples must be at least three.');
  }
  final Object? source = value['source'];
  if (source is! String ||
      source.trim().isEmpty ||
      !source.toLowerCase().contains('physical release')) {
    errors.add(
      'measurements.$name.source must identify a physical release measurement.',
    );
  }
}

num? _number(Object? value) => value is num ? value : null;
