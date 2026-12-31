/// Marks an abstract class as a generated typed HTTP client for
/// `d_rocket_builder`.
///
/// Example:
/// ```dart
/// @RestClient(baseUrl: 'https://api.example.com')
/// abstract class ApiClient {
/// @HttpGet('/users')
/// Future<List`<User>`> getUsers;
/// }
/// ```
class RestClient {
  /// Base URL applied to every method. Relative URLs are combined with the
  /// registry [baseUrl].
  final String baseUrl;

  /// Headers applied to every method. Method and parameter headers override
  /// these values.
  final Map<String, String> headers;

  /// Default timeout for every call.
  final Duration? timeout;

  const RestClient({
    this.baseUrl = '',
    this.headers = const <String, String>{},
    this.timeout,
  });
}

/// Route prefix applied at class level, similar to ASP.NET Core's
/// `[Route]` attribute.
///
/// ```dart
/// @RestClient(baseUrl: 'https://api.x.com')
/// @Route('/api/v1/todos')
/// abstract class TodoClient {
/// @HttpGet // -> GET https://api.x.com/api/v1/todos
/// Future<List`<Todo>`> getAll;
/// }
/// ```
class Route {
  final String path;

  /// Overrides the registry `baseUrl`, which is useful when one client must
  /// target a different host.
  final String? baseUrl;

  const Route(this.path, {this.baseUrl});
}
