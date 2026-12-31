/// Kind of transport described by a generated contract manifest.
enum TransportContractKind {
  /// A request/response REST contract.
  rest,

  /// A server-sent events contract.
  sse,

  /// A WebSocket contract.
  webSocket,

  /// The framework sync envelope contract.
  sync,
}
