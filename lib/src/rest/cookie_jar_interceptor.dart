import 'cookie_jar.dart';
import 'error.dart';
import 'interceptor.dart';
import 'rest_request.dart';
import 'rest_response.dart';

/// Adds stored cookies to requests and captures `Set-Cookie` responses.
class CookieJarInterceptor implements RestInterceptor {
  const CookieJarInterceptor(this.jar);

  final CookieJar jar;

  @override
  Future<RestRequest> onRequest(RestRequest request) async {
    final Uri uri = Uri.parse(request.fullUrl);
    final String? cookie = jar.headerFor(uri);
    if (cookie == null || request.headers.keys.any(_isCookieHeader)) {
      return request;
    }
    return request.copyWith(headers: <String, String>{
      ...request.headers,
      'Cookie': cookie,
    });
  }

  @override
  Future<RestResponse<dynamic>> onResponse(
    RestResponse<dynamic> response,
  ) async {
    final Uri uri = Uri.parse(response.request.fullUrl);
    final List<String> setCookies = <String>[];
    for (final MapEntry<String, String> entry in response.headers.entries) {
      if (entry.key.toLowerCase() == 'set-cookie') setCookies.add(entry.value);
    }
    jar.save(uri, setCookies);
    return response;
  }

  @override
  Future<RestException> onError(RestException error) async {
    if (error is RestHttpException) {
      final Uri uri = Uri.parse(error.request.fullUrl);
      final List<String> setCookies = <String>[];
      for (final MapEntry<String, String> entry
          in error.responseHeaders.entries) {
        if (entry.key.toLowerCase() == 'set-cookie') {
          setCookies.add(entry.value);
        }
      }
      jar.save(uri, setCookies);
    }
    return error;
  }
}

bool _isCookieHeader(String name) => name.toLowerCase() == 'cookie';
