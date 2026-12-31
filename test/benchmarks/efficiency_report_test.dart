import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../../tool/benchmarks/validate_efficiency_report.dart';

void main() {
  test('accepts a paired release report with physical provenance', () {
    expect(validateEfficiencyReport(_report()), isEmpty);
  });

  test('rejects debug builds and fewer than three samples', () {
    final Map<String, Object?> report = _report();
    (report['baseline']! as Map<String, Object?>)['buildMode'] = 'debug';
    final Map<String, Object?> firstProfile =
        (report['profiles']! as List<Map<String, Object?>>).first;
    (firstProfile['measurements']! as Map<String, Object?>)['batteryMah'] =
        <String, Object?>{
      'unit': 'mAh',
      'baseline': 1,
      'candidate': 1,
      'samples': 1,
      'source': 'device profiler',
    };

    final List<String> errors = validateEfficiencyReport(report);
    expect(errors, contains('baseline.buildMode must be release.'));
    expect(
      errors,
      contains(
        'measurements.minimal-android.batteryMah.samples must be at least three.',
      ),
    );
  });

  test('rejects unequal comparison metadata', () {
    final Map<String, Object?> report = _report();
    (report['candidate']! as Map<String, Object?>)['device'] = 'other-device';

    expect(
      validateEfficiencyReport(report),
      contains('baseline and candidate differ in device.'),
    );
  });

  test('rejects profiles without paired release artifacts', () {
    final Map<String, Object?> report = _report();
    final Map<String, Object?> artifacts =
        (report['profiles']! as List<Map<String, Object?>>).first['artifacts']!
            as Map<String, Object?>;
    artifacts.remove('candidateArtifact');

    expect(
      validateEfficiencyReport(report),
      contains(
        'Profile minimal-android.artifacts.candidateArtifact must be a '
        'non-empty string.',
      ),
    );
  });

  test('rejects synthetic or Dart-only measurement provenance', () {
    final Map<String, Object?> report = _report();
    final Map<String, Object?> measurements =
        (report['profiles']! as List<Map<String, Object?>>)
            .first['measurements']! as Map<String, Object?>;
    measurements['batteryMah'] = <String, Object?>{
      'unit': 'mAh',
      'baseline': 1,
      'candidate': 1,
      'samples': 3,
      'source': 'Dart-only synthetic benchmark',
    };

    expect(
      validateEfficiencyReport(report),
      contains(
        'measurements.minimal-android.batteryMah.source must identify a '
        'physical release measurement.',
      ),
    );
  });

  test('requires attribution references to be JSON reports', () {
    final Map<String, Object?> report = _report();
    final Map<String, Object?> artifacts =
        (report['profiles']! as List<Map<String, Object?>>).first['artifacts']!
            as Map<String, Object?>;
    artifacts['attributionReport'] = 'minimal-android-attribution.txt';

    expect(
      validateEfficiencyReport(report),
      contains(
        'Profile minimal-android.artifacts.attributionReport must reference '
        'a JSON report.',
      ),
    );
  });

  test('validates attribution files from a saved report', () async {
    final Directory directory = await Directory.systemTemp.createTemp(
      'd_rocket-efficiency-report-',
    );
    try {
      final Map<String, Object?> report = _report();
      for (final Map<String, Object?> profile
          in report['profiles']! as List<Map<String, Object?>>) {
        final String reference = (profile['artifacts']!
            as Map<String, Object?>)['attributionReport']! as String;
        await File('${directory.path}/$reference').writeAsString(
          jsonEncode(<String, Object?>{
            'n': 'Root',
            'value': 100,
            'children': <Object?>[
              <String, Object?>{'n': 'package:d_rocket', 'value': 100},
            ],
          }),
        );
      }

      expect(
        validateEfficiencyReport(report, artifactDirectory: directory),
        isEmpty,
      );

      final File invalid = File(
        '${directory.path}/minimal-android-attribution.json',
      );
      await invalid.writeAsString('{"metadata": true}');
      expect(
        validateEfficiencyReport(report, artifactDirectory: directory),
        contains(
          'Profile minimal-android.artifacts.attributionReport is not a '
          'Flutter App Size report.',
        ),
      );
    } finally {
      await directory.delete(recursive: true);
    }
  });
}

Map<String, Object?> _report() => <String, Object?>{
      'schema': 'd_rocket.efficiency-report.v2',
      'scenario': 'REST screen',
      'baseline': _build('baseline'),
      'candidate': _build('candidate'),
      'workload': <String, Object?>{
        'name': 'three account refreshes',
        'durationSeconds': 30,
        'iterations': 3,
      },
      'profiles': <Map<String, Object?>>[
        for (final String platform in <String>['android', 'ios'])
          for (final String workload in <String>[
            'minimal',
            'offline-first',
            'full-stack',
          ])
            <String, Object?>{
              'name': '$workload-$platform',
              'platform': platform,
              'artifacts': <String, Object?>{
                'baselineArtifact': '$workload-$platform-baseline-artifact',
                'candidateArtifact': '$workload-$platform-candidate-artifact',
                'attributionReport': '$workload-$platform-attribution.json',
                'artifactSha256': '$workload-$platform-sha256',
              },
              'measurements': <String, Object?>{
                for (final String metric in <String>[
                  'binaryBytes',
                  'startupMs',
                  'peakMemoryBytes',
                  'cpuMs',
                  'networkRequests',
                  'backgroundWakeups',
                  'batteryMah',
                ])
                  metric: <String, Object?>{
                    'unit': metric == 'binaryBytes' ? 'bytes' : 'count',
                    'baseline': 400,
                    'candidate': 350,
                    'samples': 3,
                    'source': 'physical release measurement',
                  },
              },
            },
      ],
      'measurements': <String, Object?>{
        'startupMs': <String, Object?>{
          'unit': 'ms',
          'baseline': 400,
          'candidate': 350,
          'samples': 3,
          'source': 'physical release measurement',
        },
      },
    };

Map<String, Object?> _build(String name) => <String, Object?>{
      'name': name,
      'commit': 'abc123',
      'dart': '3.13.7',
      'flutter': '3.38.0',
      'os': 'Android 15',
      'device': 'Pixel 9',
      'buildMode': 'release',
      'architectures': <String>['arm64-v8a'],
      'assetsHash': 'same-assets',
    };
