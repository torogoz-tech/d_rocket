import 'dart:convert';

import 'rest_multipart_exception.dart';
import 'rest_multipart_response_part.dart';

/// Parsed representation of a `multipart/*` HTTP response.
class RestMultipartResponse {
  RestMultipartResponse({
    required this.boundary,
    required List<RestMultipartResponsePart> parts,
  }) : parts = List<RestMultipartResponsePart>.unmodifiable(parts);

  /// Parses a multipart response while preserving binary part bytes.
  factory RestMultipartResponse.parse(
    List<int> bytes, {
    required String contentType,
    int maxParts = 100,
    int? maxBytes,
  }) {
    if (maxParts < 1) {
      throw ArgumentError.value(maxParts, 'maxParts', 'must be positive');
    }
    if (maxBytes != null && maxBytes < 0) {
      throw ArgumentError.value(maxBytes, 'maxBytes', 'must not be negative');
    }
    if (maxBytes != null && bytes.length > maxBytes) {
      throw RestMultipartException(
        'Multipart response exceeds the $maxBytes byte limit',
      );
    }
    final String boundary = _extractBoundary(contentType);
    final List<int> delimiter = utf8.encode('--$boundary');
    final int firstDelimiter = _indexOf(bytes, delimiter, 0);
    if (firstDelimiter < 0) {
      throw RestMultipartException('Multipart boundary was not found');
    }

    int cursor = firstDelimiter + delimiter.length;
    if (_startsWith(bytes, cursor, _closingMarker)) {
      return RestMultipartResponse(boundary: boundary, parts: const []);
    }
    cursor = _consumeLineBreak(bytes, cursor);

    final List<RestMultipartResponsePart> parts = <RestMultipartResponsePart>[];
    while (true) {
      final int headerEnd = _indexOf(bytes, _headerSeparator, cursor);
      if (headerEnd < 0) {
        throw RestMultipartException('Multipart part headers are incomplete');
      }
      final Map<String, String> headers = _parseHeaders(
        bytes.sublist(cursor, headerEnd),
      );
      final int bodyStart = headerEnd + _headerSeparator.length;
      final int boundaryStart = _findPartBoundary(
        bytes,
        delimiter,
        bodyStart,
      );
      if (boundaryStart < 0) {
        throw RestMultipartException(
          'Multipart closing boundary was not found',
        );
      }
      if (parts.length >= maxParts) {
        throw RestMultipartException(
          'Multipart response exceeds the $maxParts part limit',
        );
      }

      parts.add(
        RestMultipartResponsePart(
          headers: headers,
          bytes: bytes.sublist(bodyStart, boundaryStart),
        ),
      );

      cursor = boundaryStart + _lineBreak.length + delimiter.length;
      if (_startsWith(bytes, cursor, _closingMarker)) {
        return RestMultipartResponse(boundary: boundary, parts: parts);
      }
      cursor = _consumeLineBreak(bytes, cursor);
    }
  }

  final String boundary;
  final List<RestMultipartResponsePart> parts;

  static const List<int> _lineBreak = <int>[13, 10];
  static const List<int> _headerSeparator = <int>[13, 10, 13, 10];
  static const List<int> _closingMarker = <int>[45, 45];

  static String _extractBoundary(String contentType) {
    if (!contentType.toLowerCase().trimLeft().startsWith('multipart/')) {
      throw RestMultipartException('Content-Type is not multipart');
    }
    final RegExpMatch? match = RegExp(
      r'(?:^|;)\s*boundary\s*=\s*(?:"([^"]+)"|([^;\s]+))',
      caseSensitive: false,
    ).firstMatch(contentType);
    final String? boundary = match?.group(1) ?? match?.group(2);
    if (boundary == null || boundary.isEmpty) {
      throw RestMultipartException('Multipart Content-Type has no boundary');
    }
    return boundary;
  }

  static Map<String, String> _parseHeaders(List<int> bytes) {
    final String text = utf8.decode(bytes);
    final List<String> lines = text.split('\r\n');
    final Map<String, String> headers = <String, String>{};
    String? previousName;
    for (final String line in lines) {
      if (line.isEmpty) continue;
      if ((line.startsWith(' ') || line.startsWith('\t')) &&
          previousName != null) {
        headers[previousName] = '${headers[previousName]} ${line.trim()}';
        continue;
      }
      final int separator = line.indexOf(':');
      if (separator <= 0) {
        throw RestMultipartException('Multipart part header is malformed');
      }
      final String name = line.substring(0, separator).trim().toLowerCase();
      headers[name] = line.substring(separator + 1).trim();
      previousName = name;
    }
    return headers;
  }

  static int _findPartBoundary(
    List<int> bytes,
    List<int> delimiter,
    int start,
  ) {
    final List<int> marker = <int>[..._lineBreak, ...delimiter];
    int cursor = start;
    while (true) {
      final int found = _indexOf(bytes, marker, cursor);
      if (found < 0) return -1;
      final int suffix = found + marker.length;
      if (_startsWith(bytes, suffix, _closingMarker) ||
          _startsWith(bytes, suffix, _lineBreak)) {
        return found;
      }
      cursor = found + 1;
    }
  }

  static int _consumeLineBreak(List<int> bytes, int cursor) {
    if (!_startsWith(bytes, cursor, _lineBreak)) {
      throw RestMultipartException(
        'Multipart boundary is not followed by CRLF',
      );
    }
    return cursor + _lineBreak.length;
  }

  static bool _startsWith(List<int> bytes, int offset, List<int> value) {
    if (offset < 0 || offset + value.length > bytes.length) return false;
    for (int index = 0; index < value.length; index++) {
      if (bytes[offset + index] != value[index]) return false;
    }
    return true;
  }

  static int _indexOf(List<int> bytes, List<int> value, int start) {
    if (value.isEmpty) return start;
    for (int offset = start; offset <= bytes.length - value.length; offset++) {
      if (_startsWith(bytes, offset, value)) return offset;
    }
    return -1;
  }
}
