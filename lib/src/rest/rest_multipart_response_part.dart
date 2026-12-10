import 'dart:convert';

/// One part returned by a multipart HTTP response.
class RestMultipartResponsePart {
  RestMultipartResponsePart({
    required Map<String, String> headers,
    required List<int> bytes,
  })  : headers = Map<String, String>.unmodifiable(headers),
        bytes = List<int>.unmodifiable(bytes);

  final Map<String, String> headers;
  final List<int> bytes;

  String? get contentType => headers['content-type'];

  String? get contentDisposition => headers['content-disposition'];

  String? get name => _dispositionParameter('name');

  String? get filename {
    final String? extended = _dispositionParameter('filename*');
    if (extended != null) return _decodeExtendedParameter(extended);
    return _dispositionParameter('filename');
  }

  /// Decodes the part as UTF-8. Use [bytes] for binary content.
  String get text => utf8.decode(bytes);

  String? _dispositionParameter(String parameter) {
    final String? disposition = contentDisposition;
    if (disposition == null) return null;
    final RegExpMatch? match = RegExp(
      '${RegExp.escape(parameter)}\\s*=\\s*(?:"([^"]*)"|([^;\\s]+))',
      caseSensitive: false,
    ).firstMatch(disposition);
    return match?.group(1) ?? match?.group(2);
  }
}

String _decodeExtendedParameter(String value) {
  final int separator = value.indexOf("''");
  final String encoded = separator < 0 ? value : value.substring(separator + 2);
  try {
    return Uri.decodeComponent(encoded);
  } on FormatException {
    return encoded;
  }
}
