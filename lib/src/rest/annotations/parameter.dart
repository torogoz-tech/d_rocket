/// Parameter annotations that determine where a request value comes from.
///
/// - [Body]: request body serialized to JSON by the d_rocket serializer.
/// - [Query]: query string `?name=value`.
/// - [Path]: route segment `{name}`.
/// - [Header]: header HTTP.
/// - [Field]: form-urlencoded.
/// - [Part]: multipart.
sealed class Parameter {
  final String? name;
  const Parameter({this.name});
}

/// Serializes the argument as the request body (JSON).
class Body extends Parameter {
  const Body();
}

/// Sends the argument as `?{name}={value}`. When `name` is `null`, the Dart
/// parameter name is used.
// Each annotation child (Query, Path, ...) re-declares
// the `name` field that [Parameter] already declares. The
// `lints/recommended` rule `overridden_fields` flags this,
// but the alternative (using `super.name` in a positional
// constructor) doesn't work because [Parameter]'s `name`
// is a NAMED parameter, not a positional one. Keeping
// the field is the lowest-friction option for the public
// API.
// ignore_for_file: overridden_fields

class Query extends Parameter {
  const Query([this.name]);
  @override
  final String? name;
}

/// Replaces a `{name}` placeholder in the method route.
class Path extends Parameter {
  const Path([this.name]);
  @override
  final String? name;
}

/// Sends the argument as an HTTP header (`name` or `name: value`).
class Header extends Parameter {
  const Header([this.name]);
  @override
  final String? name;
}

/// Sends the argument as `application/x-www-form-urlencoded` data.
class Field extends Parameter {
  const Field([this.name]);
  @override
  final String? name;
}

/// Sends the argument as a `multipart/form-data` part.
class Part extends Parameter {
  const Part([this.name]);
  @override
  final String? name;
}

/// Raw body (`String` or `List<int>`). It is sent unchanged instead of being
/// serialized as JSON.
class RawBody extends Parameter {
  const RawBody();
}
