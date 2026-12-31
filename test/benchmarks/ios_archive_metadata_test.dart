import 'dart:io';

import 'package:test/test.dart';

import '../../tool/benchmarks/ios_archive_metadata.dart';

void main() {
  late Directory directory;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('d_rocket-ios-meta-');
  });

  tearDown(() async {
    await directory.delete(recursive: true);
  });

  test('sums valid archive metadata rows', () {
    final File file = File('${directory.path}/archive.tsv')
      ..writeAsStringSync(
        '/tmp/a\t12\t${List.filled(64, 'a').join()}\n'
        '/tmp/b\t8\t${List.filled(64, 'B').join()}\n',
      );
    final List<String> failures = <String>[];

    expect(readIosArchiveBytes(file, failures), 20);
    expect(failures, isEmpty);
  });

  test('rejects malformed rows and hashes', () {
    final File file = File('${directory.path}/archive.tsv')
      ..writeAsStringSync('/tmp/a\t12\tbad-hash\n');
    final List<String> failures = <String>[];

    expect(readIosArchiveBytes(file, failures), 0);
    expect(failures.single, contains('invalid archive metadata values'));
  });

  test('rejects missing and empty metadata', () {
    final List<String> missingFailures = <String>[];
    expect(
      readIosArchiveBytes(
          File('${directory.path}/missing.tsv'), missingFailures),
      0,
    );
    expect(missingFailures.single, contains('missing archive metadata'));

    final File empty = File('${directory.path}/empty.tsv')
      ..writeAsStringSync('');
    final List<String> emptyFailures = <String>[];
    expect(readIosArchiveBytes(empty, emptyFailures), 0);
    expect(emptyFailures.single, contains('archive metadata is empty'));
  });
}
