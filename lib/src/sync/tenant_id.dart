/// A tenant identifier used to isolate synchronisation state.
class TenantId {
  /// Creates a [TenantId] from a stable tenant value.
  const TenantId(this.value);

  /// The stable tenant value.
  final String value;

  @override
  bool operator ==(Object other) => other is TenantId && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'TenantId($value)';
}
