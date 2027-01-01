import 'dart:convert';
import 'dart:io';

const List<String> _packages = <String>[
  'd_rocket',
  'd_rocket_builder',
  'd_rocket_lints',
  'd_rocket_engine_sqlite',
  'd_rocket_engine_postgres',
  'd_rocket_engine_web',
  'd_rocket_engine_mobile',
  'd_rocket_flutter',
];

Future<void> main(List<String> arguments) async {
  final String release = _versionFrom(arguments);
  final versions = <String, String>{
    for (final package in _packages) package: release,
    if (release == '3.0.2' || release == '3.0.3') ...{
      for (final package in _packages.skip(2)) package: '3.0.1',
      'd_rocket_engine_sqlite': '3.0.2',
    },
  };
  final HttpClient client = HttpClient();
  final List<String> failures = <String>[];

  try {
    for (final String package in _packages) {
      final String version = versions[package]!;
      final Uri uri = Uri.https('pub.dev', '/api/packages/$package');
      try {
        final HttpClientRequest request = await client.getUrl(uri);
        final HttpClientResponse response = await request.close();
        final String body = await response.transform(utf8.decoder).join();
        if (response.statusCode != HttpStatus.ok) {
          failures
              .add('$package: pub.dev returned HTTP ${response.statusCode}');
          continue;
        }
        final Object? decoded = jsonDecode(body);
        if (decoded is! Map<String, dynamic>) {
          failures.add('$package: invalid pub.dev API response');
          continue;
        }
        final Object? availableVersions = decoded['versions'];
        final bool available = availableVersions is List<Object?> &&
            availableVersions.any(
              (Object? entry) =>
                  entry is Map<String, dynamic> && entry['version'] == version,
            );
        if (!available) {
          final Object? latest =
              (decoded['latest'] as Map<String, dynamic>?)?['version'];
          failures.add(
            '$package: $version is not published '
            '(latest: ${latest ?? 'unknown'})',
          );
          continue;
        }
        stdout.writeln('$package: $version is published');
      } on Object catch (error) {
        failures.add('$package: unable to query pub.dev ($error)');
      }
    }
  } finally {
    client.close(force: true);
  }

  if (failures.isNotEmpty) {
    stderr.writeln(
      'Published package graph is not ready for d_rocket $release:',
    );
    for (final String failure in failures) {
      stderr.writeln('- $failure');
    }
    exitCode = 1;
    return;
  }
  final index = arguments.indexOf('--pin-consumer');
  if (index >= 0) {
    final file = File(arguments[index + 1]);
    var yaml = file.readAsStringSync();
    for (final entry in versions.entries) {
      final key = '  ${entry.key}: ^3.0.0';
      if (!yaml.contains(key)) {
        throw StateError('Missing dependency ${entry.key}');
      }
      yaml = yaml.replaceFirst(key, '  ${entry.key}: ${entry.value}');
    }
    file.writeAsStringSync(yaml);
  }
  stdout.writeln('Verified ${versions.length} hosted packages for $release.');
}

String _versionFrom(List<String> arguments) {
  final int index = arguments.indexOf('--version');
  if (index < 0 || index + 1 >= arguments.length) {
    return '3.0.3';
  }
  return arguments[index + 1];
}
