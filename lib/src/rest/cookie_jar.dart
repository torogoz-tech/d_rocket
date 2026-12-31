import 'cookie.dart';

/// Small, platform-neutral cookie store for REST sessions.
///
/// It intentionally implements the request/response cookie rules needed by
/// ordinary API calls. Secure persistence remains an application concern.
class CookieJar {
  final Map<String, Cookie> _cookies = <String, Cookie>{};

  /// Returns cookies applicable to [uri] as a request `Cookie` header.
  String? headerFor(Uri uri) {
    _removeExpired();
    final List<String> values = <String>[];
    for (final Cookie cookie in _cookies.values) {
      if (cookie.matches(uri)) values.add('${cookie.name}=${cookie.value}');
    }
    return values.isEmpty ? null : values.join('; ');
  }

  /// Stores `Set-Cookie` values returned for [uri].
  void save(Uri uri, Iterable<String> setCookieHeaders) {
    for (final String header in setCookieHeaders) {
      final List<String> segments = header.split(';');
      if (segments.isEmpty) continue;
      final int equals = segments.first.indexOf('=');
      if (equals <= 0) continue;
      final String name = segments.first.substring(0, equals).trim();
      final String value = segments.first.substring(equals + 1).trim();
      if (name.isEmpty) continue;

      String domain = uri.host.toLowerCase();
      String path = _defaultPath(uri.path);
      DateTime? expiresAt;
      bool? secure;
      for (final String rawAttribute in segments.skip(1)) {
        final String attribute = rawAttribute.trim();
        final int attributeEquals = attribute.indexOf('=');
        final String key = (attributeEquals < 0
                ? attribute
                : attribute.substring(0, attributeEquals))
            .toLowerCase();
        final String attributeValue = attributeEquals < 0
            ? ''
            : attribute.substring(attributeEquals + 1).trim();
        if (key == 'domain' && attributeValue.isNotEmpty) {
          domain = attributeValue.toLowerCase().replaceFirst('.', '');
        } else if (key == 'path' && attributeValue.isNotEmpty) {
          path = attributeValue;
        } else if (key == 'max-age') {
          final int? seconds = int.tryParse(attributeValue);
          if (seconds != null) {
            expiresAt = DateTime.now().toUtc().add(Duration(seconds: seconds));
          }
        } else if (key == 'expires') {
          expiresAt = DateTime.tryParse(attributeValue);
        } else if (key == 'secure') {
          secure = true;
        }
      }
      final String storageKey = _key(domain, path, name);
      if (expiresAt != null && !expiresAt.isAfter(DateTime.now().toUtc())) {
        _cookies.remove(storageKey);
      } else {
        _cookies[storageKey] = Cookie(
          name: name,
          value: value,
          domain: domain,
          path: path,
          expiresAt: expiresAt,
          secure: secure ?? false,
        );
      }
    }
    _removeExpired();
  }

  /// Removes all stored cookies.
  void clear() => _cookies.clear();

  void _removeExpired() {
    final DateTime now = DateTime.now().toUtc();
    _cookies.removeWhere(
      (_, Cookie cookie) =>
          cookie.expiresAt != null && !cookie.expiresAt!.isAfter(now),
    );
  }
}

String _key(String domain, String path, String name) =>
    '$domain\u0000$path\u0000$name';

String _defaultPath(String path) {
  if (path.isEmpty || !path.startsWith('/')) return '/';
  final int slash = path.lastIndexOf('/');
  return slash <= 0 ? '/' : path.substring(0, slash);
}
