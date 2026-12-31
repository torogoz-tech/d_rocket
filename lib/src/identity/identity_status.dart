/// Lifecycle state of an application identity session.
enum IdentityStatus {
  anonymous,
  authenticated,
  refreshing,
  expired,
  loggedOut,
  failed,
  disposed,
}
