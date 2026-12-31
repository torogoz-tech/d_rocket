/// A removable callback registration owned by an [IdentitySessionManager].
class IdentityLogoutRegistration {
  IdentityLogoutRegistration._(this._remove);

  /// Creates a registration owned by an identity manager.
  static IdentityLogoutRegistration create(void Function() remove) =>
      IdentityLogoutRegistration._(remove);

  final void Function() _remove;
  bool _removed = false;

  /// Removes the callback. Repeated calls are harmless.
  void dispose() {
    if (_removed) return;
    _removed = true;
    _remove();
  }
}
