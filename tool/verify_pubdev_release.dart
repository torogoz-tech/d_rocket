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
  final String version = _versionFrom(arguments);
  final HttpClient client = HttpClient();
  final List<String> failures = <String>[];

  try {
    for (final String package in _packages) {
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
        final Object? versions = decoded['versions'];
        final bool available = versions is List<Object?> &&
            versions.any(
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
      'Published package graph is not ready for d_rocket $version:',
    );
    for (final String failure in failures) {
      stderr.writeln('- $failure');
    }
    exitCode = 1;
    return;
  }
  stdout.writeln('All ${_packages.length} d_rocket packages publish $version.');
}

String _versionFrom(List<String> arguments) {
  final int index = arguments.indexOf('--version');
  if (index < 0 || index + 1 >= arguments.length) {
    return '3.0.0';
  }
  return arguments[index + 1];
}
