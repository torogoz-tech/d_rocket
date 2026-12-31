/// Parsed RFC 8288 links commonly used by REST pagination responses.
class RestLinkHeader {
  const RestLinkHeader({
    this.first,
    this.previous,
    this.next,
    this.last,
  });

  /// Parses a case-insensitive `Link` response header.
  factory RestLinkHeader.fromHeaders(Map<String, String> headers) {
    String? raw;
    for (final MapEntry<String, String> entry in headers.entries) {
      if (entry.key.toLowerCase() == 'link') {
        raw = raw == null ? entry.value : '$raw,${entry.value}';
      }
    }
    if (raw == null || raw.trim().isEmpty) return const RestLinkHeader();

    Uri? first;
    Uri? previous;
    Uri? next;
    Uri? last;
    for (final String value in raw.split(',')) {
      final Match? match = _entryPattern.firstMatch(value.trim());
      if (match == null) continue;
      final String? target = match.group(1);
      final String? relations = match.group(2);
      if (target == null || relations == null) continue;
      final Uri? uri = Uri.tryParse(target);
      if (uri == null) continue;
      final Set<String> rels = relations
          .split(RegExp(r'\s+'))
          .map((String relation) => relation.toLowerCase())
          .toSet();
      if (rels.contains('first')) first ??= uri;
      if (rels.contains('prev') || rels.contains('previous')) {
        previous ??= uri;
      }
      if (rels.contains('next')) next ??= uri;
      if (rels.contains('last')) last ??= uri;
    }
    return RestLinkHeader(
      first: first,
      previous: previous,
      next: next,
      last: last,
    );
  }

  final Uri? first;
  final Uri? previous;
  final Uri? next;
  final Uri? last;

  static final RegExp _entryPattern = RegExp(
    r'''^<([^>]+)>\s*;\s*rel\s*=\s*["']([^"']+)["']''',
    caseSensitive: false,
  );
}
