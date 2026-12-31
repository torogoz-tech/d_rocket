/// Validates SQL identifiers before they are interpolated into generated SQL.
library;

/// Security boundary for SQL identifiers generated from model metadata.
///
/// Values are never accepted as SQL identifiers from query data. Runtime
/// values must be sent through [SqlFragment.binds]. This class only accepts
/// the conservative identifier subset used by generated d_rocket metadata.
class SqlIdentifier {
  const SqlIdentifier._();

  static final RegExp _pattern = RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$');

  /// Validates [value] and returns it unchanged for safe interpolation.
  static String validate(String value, {String name = 'identifier'}) {
    if (!_pattern.hasMatch(value)) {
      throw ArgumentError.value(
        value,
        name,
        'must contain only ASCII letters, digits, and underscores, and '
        'must not start with a digit',
      );
    }
    return value;
  }
}
