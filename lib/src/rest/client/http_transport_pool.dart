import 'dart:async';

import 'package:http/http.dart' as http;

import '../cancel_token.dart';
import 'http_exchange.dart';

/// One owned transport per simultaneous exchange. Sequential requests reuse
/// idle connections, and a failed open can be closed in isolation.
class HttpTransportPool {
  HttpTransportPool(this._injected) {
    if (_injected == null) _idle.add(http.Client());
  }

  // Bound idle retention without restricting callers' existing parallelism.
  static const _maxIdle = 6;
  final http.Client? _injected;
  final _zone = Zone.current;
  final _idle = <http.Client>[];
  final _active = <HttpExchange>{};
  bool _closed = false;

  HttpExchange acquire() {
    if (_closed) throw RequestCancelledException('client closed');
    final client = _injected ??
        (_idle.isEmpty
            ? _zone.run<http.Client>(() => http.Client())
            : _idle.removeLast());
    final exchange = HttpExchange(client, owned: _injected == null);
    _active.add(exchange);
    return exchange;
  }

  void release(HttpExchange exchange) {
    if (!_active.remove(exchange) || !exchange.owned || exchange.aborted) {
      return;
    }
    if (_closed || _idle.length >= _maxIdle) {
      exchange.client.close();
    } else {
      _idle.add(exchange.client);
    }
  }

  void close() {
    if (_closed) return;
    _closed = true;
    for (final exchange in _active.toList()) {
      exchange.cancel('client closed');
    }
    for (final client in _idle) {
      client.close();
    }
    _idle.clear();
  }
}
