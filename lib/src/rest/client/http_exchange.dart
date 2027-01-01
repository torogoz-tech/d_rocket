import 'dart:async';

import 'package:http/http.dart' as http;

import '../cancel_token.dart';
import '../rest_streaming_body.dart';
import '../rest_transfer_progress.dart';
import '../rest_transfer_progress_callback.dart';

/// Owns the subscriptions and the abort signal for exactly one HTTP call.
class HttpExchange {
  HttpExchange(this.client, {required this.owned});

  final http.Client client;
  final bool owned;
  final _abort = Completer<void>();
  final _result = Completer<(http.StreamedResponse, List<int>)>();
  StreamSubscription<List<int>>? _response;
  StreamSubscription<List<int>>? _upload;
  http.StreamedRequest? _streamed;
  Timer? _deadline;
  void Function()? _detach;

  Future<void> get abortTrigger => _abort.future;
  bool get aborted => _abort.isCompleted;

  Future<(http.StreamedResponse, List<int>)> send(
    http.BaseRequest request, {
    required Duration timeout,
    required CancelToken? token,
    required RestStreamingBody? upload,
    required RestTransferProgressCallback? onProgress,
  }) async {
    try {
      _detach = token?.onCancel(cancel);
      if (!_result.isCompleted) {
        if (timeout <= Duration.zero) {
          _expire(timeout);
        } else {
          _deadline = Timer(timeout, () => _expire(timeout));
          unawaited(_transfer(request, upload, onProgress));
        }
      }
      return await _result.future;
    } finally {
      _deadline?.cancel();
      _detach?.call();
      _stopUpload();
    }
  }

  void cancel(String reason) => _fail(RequestCancelledException(reason));

  void _expire(Duration timeout) =>
      _fail(TimeoutException('HTTP request timed out', timeout));

  void _fail(Object error, [StackTrace? stack]) {
    if (_result.isCompleted) return;
    // IOClient only installs its abort listener after openUrl resolves.
    // Closing this exclusive transport also cancels a pending socket task.
    // Let a just-created ConnectionTask register with dart:io before close.
    if (owned) scheduleMicrotask(client.close);
    _result.completeError(error, stack);
    _abort.complete();
    _stopUpload();
    final response = _response;
    if (response != null) unawaited(_release(response));
  }

  static Future<void> _release(
      StreamSubscription<List<int>> subscription) async {
    try {
      await subscription.cancel();
    } catch (_) {
      // A cleanup failure must not replace the original transport error.
    }
  }

  void _stopUpload() {
    final subscription = _upload;
    _upload = null;
    if (subscription != null) unawaited(_release(subscription));
    final request = _streamed;
    _streamed = null;
    if (request != null) {
      // A transport stalled before finalize may never listen to this sink.
      request.sink.close().ignore();
    }
  }

  void _startUpload(http.StreamedRequest request, RestStreamingBody source,
      RestTransferProgressCallback? onProgress) {
    _streamed = request;
    var sent = 0;
    _upload = source.chunks.listen((chunk) {
      if (_result.isCompleted) return;
      try {
        sent += chunk.length;
        onProgress?.call(RestTransferProgress(
          sentBytes: sent,
          totalSentBytes: source.totalBytes,
        ));
        if (!_result.isCompleted) request.sink.add(chunk);
      } catch (error, stack) {
        _fail(error, stack);
      }
    }, onError: _fail, onDone: _stopUpload, cancelOnError: true);
  }

  Future<void> _transfer(http.BaseRequest request, RestStreamingBody? upload,
      RestTransferProgressCallback? onProgress) async {
    try {
      if (upload != null) {
        _startUpload(request as http.StreamedRequest, upload, onProgress);
      }
      if (_result.isCompleted) return;
      final response = await client.send(request);
      if (_result.isCompleted) {
        // A caller-owned client can ignore abortTrigger and return late.
        await _release(response.stream.listen(null, onError: (Object _) {}));
        return;
      }
      final bytes = <int>[];
      _response = response.stream.listen(
          (chunk) {
            if (_result.isCompleted) return;
            try {
              bytes.addAll(chunk);
              onProgress?.call(RestTransferProgress(
                receivedBytes: bytes.length,
                totalReceivedBytes: response.contentLength,
              ));
            } catch (error, stack) {
              _fail(error, stack);
            }
          },
          onError: _fail,
          onDone: () {
            if (!_result.isCompleted) _result.complete((response, bytes));
          },
          cancelOnError: true);
    } catch (error, stack) {
      _fail(error, stack);
    }
  }
}
