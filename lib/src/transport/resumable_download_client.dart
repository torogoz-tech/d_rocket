import 'dart:async';

import 'package:http/http.dart' as http;

import '../rest/cancel_token.dart';
import '../rest/rest_transfer_progress.dart';
import '../sync/resumable_attachment_chunk.dart';
import '../sync/resumable_attachment_state.dart';
import 'transport_policy.dart';
import 'transport_streaming_client.dart';

/// Downloads an attachment in resumable chunks.
///
/// The consumer owns persistence. [onChunk] is awaited before the checkpoint
/// advances, so a caller can write a chunk to disk and persist the returned
/// [ResumableAttachmentState] only after that write succeeds.
class ResumableDownloadClient {
  ResumableDownloadClient({
    TransportStreamingClient? streamingClient,
    http.Client? httpClient,
    TransportPolicy policy = const TransportPolicy(),
    int maxAttempts = 1,
  })  : _streamingClient = streamingClient ??
            TransportStreamingClient(
              httpClient: httpClient,
              policy: policy,
              maxAttempts: maxAttempts,
            ),
        _ownsStreamingClient = streamingClient == null,
        assert(streamingClient == null || httpClient == null);

  final TransportStreamingClient _streamingClient;
  final bool _ownsStreamingClient;
  bool _closed = false;

  /// Downloads [uri] and confirms each chunk after [onChunk] completes.
  ///
  /// A `206` response continues from [resumeFrom]. A `200` response means the
  /// server ignored the range request, so the checkpoint is reset to zero.
  Future<ResumableAttachmentState> download(
    Uri uri, {
    required String attachmentId,
    required FutureOr<void> Function(ResumableAttachmentChunk chunk) onChunk,
    ResumableAttachmentState? resumeState,
    int resumeFrom = 0,
    int? totalBytes,
    Map<String, String> headers = const <String, String>{},
    String? ifRange,
    CancelToken? cancelToken,
    void Function(RestTransferProgress progress)? onProgress,
    FutureOr<void> Function(ResumableAttachmentState state)? onCheckpoint,
  }) async {
    if (_closed) throw StateError('ResumableDownloadClient is closed.');
    if (attachmentId.isEmpty) {
      throw ArgumentError.value(
        attachmentId,
        'attachmentId',
        'must not be empty',
      );
    }
    if (resumeFrom < 0) {
      throw ArgumentError.value(
        resumeFrom,
        'resumeFrom',
        'must not be negative',
      );
    }
    if (resumeState != null && resumeFrom != 0) {
      throw ArgumentError(
        'Use resumeState or resumeFrom, not both.',
      );
    }
    if (resumeState != null && resumeState.attachmentId != attachmentId) {
      throw ArgumentError.value(
        resumeState.attachmentId,
        'resumeState',
        'must belong to the requested attachment',
      );
    }
    final int requestedOffset = resumeState?.committedBytes ?? resumeFrom;
    final String? requestedValidator = ifRange ?? resumeState?.validator;
    final int? requestedTotal = totalBytes ?? resumeState?.totalBytes;

    final http.StreamedResponse response = await _streamingClient.download(
      uri,
      headers: headers,
      cancelToken: cancelToken,
      onProgress: onProgress,
      resumeFrom: requestedOffset == 0 ? null : requestedOffset,
      ifRange: requestedValidator,
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      await response.stream.drain<void>();
      throw http.ClientException(
        'Resumable download failed with HTTP ${response.statusCode}.',
        response.request?.url ?? uri,
      );
    }
    final int effectiveOffset =
        response.statusCode == 206 ? requestedOffset : 0;
    final int resolvedTotal = _resolveTotalBytes(
      response,
      effectiveOffset,
      requestedTotal,
      response.statusCode == 206,
    );
    final String? responseValidator = _headerValue(response, 'etag') ??
        _headerValue(response, 'last-modified') ??
        requestedValidator;
    ResumableAttachmentState state = ResumableAttachmentState(
      attachmentId: attachmentId,
      totalBytes: resolvedTotal,
      committedBytes: effectiveOffset,
      validator: responseValidator,
    );
    await onCheckpoint?.call(state);
    int offset = effectiveOffset;
    await for (final List<int> bytes in response.stream) {
      if (bytes.isEmpty) continue;
      _throwIfCancelled(cancelToken);
      final ResumableAttachmentChunk chunk = ResumableAttachmentChunk(
        attachmentId: attachmentId,
        offset: offset,
        totalBytes: resolvedTotal,
        bytes: List<int>.unmodifiable(bytes),
        isFinal: offset + bytes.length == resolvedTotal,
      );
      await onChunk(chunk);
      offset = chunk.endOffset;
      state = state.commit(offset);
      await onCheckpoint?.call(state);
    }
    _throwIfCancelled(cancelToken);
    if (offset != resolvedTotal) {
      throw FormatException(
        'Resumable download ended at $offset bytes; expected $resolvedTotal.',
      );
    }
    return state;
  }

  /// Closes the owned streaming transport.
  void close() {
    if (_closed) return;
    _closed = true;
    if (_ownsStreamingClient) _streamingClient.close();
  }

  int _resolveTotalBytes(
    http.StreamedResponse response,
    int effectiveOffset,
    int? requestedTotal,
    bool rangeAccepted,
  ) {
    final String? contentRange = response.headers['content-range'];
    final RegExpMatch? match = contentRange == null
        ? null
        : RegExp(r'^bytes\s+\d+-\d+/(\d+)$', caseSensitive: false)
            .firstMatch(contentRange);
    final int? rangedTotal = int.tryParse(match?.group(1) ?? '');
    final int? contentLength = response.contentLength ??
        int.tryParse(response.headers['content-length'] ?? '');
    final int? inferredTotal = rangedTotal ??
        (contentLength == null ? null : contentLength + effectiveOffset);
    final int? resolved =
        rangeAccepted ? (inferredTotal ?? requestedTotal) : inferredTotal;
    if (resolved == null || resolved < effectiveOffset) {
      throw FormatException(
        'Resumable downloads require a valid total byte count.',
      );
    }
    return resolved;
  }

  String? _headerValue(http.StreamedResponse response, String name) {
    for (final MapEntry<String, String> entry in response.headers.entries) {
      if (entry.key.toLowerCase() == name) return entry.value;
    }
    return null;
  }

  void _throwIfCancelled(CancelToken? token) {
    if (token?.isCancelled == true) {
      throw RequestCancelledException(token!.reason ?? 'cancelled');
    }
  }
}
