import 'dart:convert';

import 'size_attribution_summary.dart';

/// Parses and summarizes a Flutter `--analyze-size` App Size report.
SizeAttributionSummary summarizeSizeAttribution(String source) {
  final Object? decoded = jsonDecode(source);
  if (decoded is! Map) {
    throw const FormatException('App Size report root must be an object.');
  }
  if (decoded['n'] is! String || decoded['value'] is! num) {
    throw const FormatException('App Size report is missing its root node.');
  }
  if (decoded['children'] is! List) {
    throw const FormatException(
        'App Size report is missing its children tree.');
  }

  final Map<String, int> bytesByCategory = <String, int>{
    'flutter': 0,
    'd_rocket': 0,
    'application': 0,
    'native': 0,
    'resources': 0,
  };
  _walkAttributionNode(decoded, <String>[], bytesByCategory);
  return SizeAttributionSummary(Map<String, int>.unmodifiable(bytesByCategory));
}

void _walkAttributionNode(
  Object? value,
  List<String> path,
  Map<String, int> bytesByCategory,
) {
  if (value is! Map) return;
  final Object? nameValue = value['n'];
  final Object? sizeValue = value['value'];
  final Object? childrenValue = value['children'];
  final String? name = nameValue is String ? nameValue : null;
  final int? size = sizeValue is num ? sizeValue.toInt() : null;
  final List<String> currentPath =
      name == null ? path : <String>[...path, name];
  // Parent nodes repeat the size of their children. Count leaves only so the
  // category totals remain additive and can be compared without double count.
  if (size != null &&
      name != null &&
      currentPath.length > 1 &&
      (childrenValue is! List || childrenValue.isEmpty)) {
    bytesByCategory[_categoryFor(currentPath)] =
        bytesByCategory[_categoryFor(currentPath)]! + size;
  }
  if (childrenValue is List) {
    for (final Object? child in childrenValue) {
      _walkAttributionNode(child, currentPath, bytesByCategory);
    }
  }
}

String _categoryFor(List<String> path) {
  final String joined = path.join('/').toLowerCase();
  if (joined.contains('package:d_rocket_3_benchmark_')) {
    return 'application';
  }
  if (joined.contains('package:d_rocket')) return 'd_rocket';
  if (joined.contains('package:flutter') || joined.contains('dart:')) {
    return 'flutter';
  }
  if (joined.contains('/assets') ||
      joined.contains('/resources') ||
      joined.contains('/res/')) {
    return 'resources';
  }
  return 'native';
}
