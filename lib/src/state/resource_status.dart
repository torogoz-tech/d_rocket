/// Lifecycle status of a data resource operation.
enum ResourceStatus {
  idle,
  connecting,
  connected,
  loading,
  refreshing,
  data,
  stale,
  error,
  failed,
  retrying,
  submitting,
  stopped,
  cancelled,
  disposed,
}
