import 'dart:io';

/// Sums and validates the deterministic metadata emitted for an iOS archive.
int readIosArchiveBytes(File file, List<String> failures) {
  if (!file.existsSync()) {
    failures.add('missing archive metadata: ${file.path}');
    return 0;
  }
  int total = 0;
  final List<String> lines = file.readAsLinesSync();
  if (lines.isEmpty) {
    failures.add('archive metadata is empty: ${file.path}');
    return 0;
  }
  for (final String line in lines) {
    final List<String> fields = line.split('\t');
    if (fields.length != 3) {
      failures.add('invalid archive metadata row in ${file.path}');
      return 0;
    }
    final int? bytes = int.tryParse(fields[1]);
    if (bytes == null ||
        bytes < 0 ||
        !RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(fields[2])) {
      failures.add('invalid archive metadata values in ${file.path}');
      return 0;
    }
    total += bytes;
  }
  if (total == 0) {
    failures.add('archive metadata has no bytes: ${file.path}');
    return 0;
  }
  return total;
}
