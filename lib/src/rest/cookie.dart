/// One scoped HTTP cookie held by [CookieJar].
class Cookie {
  const Cookie({
    required this.name,
    required this.value,
    required this.domain,
    required this.path,
    required this.expiresAt,
    required this.secure,
  });

  final String name;
  final String value;
  final String domain;
  final String path;
  final DateTime? expiresAt;
  final bool secure;

  bool matches(Uri uri) {
    final String host = uri.host.toLowerCase();
    final bool domainMatches = host == domain || host.endsWith('.$domain');
    final bool pathMatches =
        path == '/' || uri.path == path || uri.path.startsWith('$path/');
    final bool schemeMatches = !secure || uri.scheme == 'https';
    return domainMatches && pathMatches && schemeMatches;
  }
}
