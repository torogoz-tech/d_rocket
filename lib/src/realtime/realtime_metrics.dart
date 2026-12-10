/// Counters collected by a realtime reconnector.
class RealtimeMetrics {
  int connectionAttempts = 0;
  int successfulConnections = 0;
  int reconnects = 0;
  int receivedMessages = 0;
  int acknowledgedMessages = 0;
  int errors = 0;
  int droppedMessages = 0;

  void recordAttempt() => connectionAttempts++;
  void recordConnected() => successfulConnections++;
  void recordReconnect() => reconnects++;
  void recordMessage() => receivedMessages++;
  void recordAcknowledgement() => acknowledgedMessages++;
  void recordError() => errors++;
  void recordDropped() => droppedMessages++;

  void reset() {
    connectionAttempts = 0;
    successfulConnections = 0;
    reconnects = 0;
    receivedMessages = 0;
    acknowledgedMessages = 0;
    errors = 0;
    droppedMessages = 0;
  }
}
