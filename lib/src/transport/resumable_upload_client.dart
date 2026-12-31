import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../rest/cancel_token.dart';
import '../rest/client/http_client.dart';
import '../rest/rest_request.dart';
import '../rest/rest_response.dart';
import '../rest/rest_transfer_progress.dart';
import '../rest/rest_transfer_progress_callback.dart';
import '../sync/resumable_attachment_state.dart';

/// Uploads a byte buffer in resumable, acknowledged HTTP chunks.
///
/// The server must return the committed absolute offset in the
/// X-Upload-Offset response header. A 2xx or 308 response is accepted;
/// the next request starts at that committed offset. The client never reports
/// bytes as committed until the server acknowledges them.
class ResumableUploadClient {
  /// Creates an upload client using [httpClient], or an owned client by
  /// default.
  ResumableUploadClient({http.Client? httpClient, HttpClient? restClient})
      : _httpClient = httpClient ?? http.Client(),
        _restClient = restClient,
        _ownsHttpClient = httpClient == null && restClient == null,
        assert(httpClient == null || restClient == null);

  final http.Client _httpClient;
  final HttpClient? _restClient;
  final bool _ownsHttpClient;
  bool _closed = false;

  /// Uploads [bytes] in chunks and returns the final committed state.
  Future<ResumableAttachmentState> upload(
    Uri uri, {
    required String attachmentId,
    required Uint8List bytes,
    int chunkSize = 256 * 1024,
    int resumeFrom = 0,
    Map<String, String> headers = const <String, String>{},
    CancelToken? cancelToken,
    void Function(RestTransferProgress progress)? onProgress,
  }) async {
    if (_closed) throw StateError('ResumableUploadClient is closed.');
    if (attachmentId.isEmpty) {
      throw ArgumentError.value(
        attachmentId,
        'attachmentId',
        'must not be empty',
      );
    }
    if (chunkSize <= 0) {
      throw ArgumentError.value(chunkSize, 'chunkSize', 'must be positive');
    }
    if (resumeFrom < 0 || resumeFrom > bytes.length) {
      throw ArgumentError.value(
        resumeFrom,
        'resumeFrom',
        'must be within the attachment bounds',
      );
    }

    int committed = resumeFrom;
    onProgress?.call(
      RestTransferProgress(sentBytes: committed, totalSentBytes: bytes.length),
    );
    while (committed < bytes.length) {
      _throwIfCancelled(cancelToken);
      final int endExclusive = (committed + chunkSize).clamp(0, bytes.length);
      final List<int> chunk = bytes.sublist(committed, endExclusive);
      final http.Request request = http.Request('PUT', uri)
        ..headers.addAll(headers)
        ..headers['X-Upload-Id'] = attachmentId
        ..headers['Content-Type'] = 'application/octet-stream'
        ..headers['Content-Range'] =
            'bytes $committed-${endExclusive - 1}/${bytes.length}'
        ..bodyBytes = chunk;

      final _UploadResponse response = await _send(
        request,
        cancelToken,
        onProgress: onProgress,
      );
      final int acknowledged = _readOffset(response, endExclusive);
      if (acknowledged < committed || acknowledged > bytes.length) {
        throw FormatException(
          'Upload server acknowledged invalid offset $acknowledged '
          'for attachment of ${bytes.length} bytes.',
        );
      }
      if (acknowledged == committed && chunk.isNotEmpty) {
        throw FormatException(
          'Upload server did not advance the committed offset from $committed.',
        );
      }
      committed = acknowledged;
      onProgress?.call(
        RestTransferProgress(
          sentBytes: committed,
          totalSentBytes: bytes.length,
        ),
      );
    }
    return ResumableAttachmentState(
      attachmentId: attachmentId,
      totalBytes: bytes.length,
      committedBytes: committed,
    );
  }

  /// Closes the owned HTTP transport. Caller-owned transports remain open.
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    if (_ownsHttpClient) _httpClient.close();
  }

  Future<_UploadResponse> _send(
    http.Request request,
    CancelToken? token, {
    required RestTransferProgressCallback? onProgress,
  }) async {
    if (_restClient != null) {
      final HttpClient restClient = _restClient;
      final RestResponse<dynamic> response = await restClient.execute(
        RestRequest(
          method: request.method,
          path: request.url.toString(),
          headers: request.headers,
          body: request.bodyBytes,
          cancelToken: token,
          onProgress: onProgress,
        ),
        decoder: (Object? value) => value,
        cancelToken: token,
      );
      return _UploadResponse(
        statusCode: response.statusCode,
        headers: response.headers,
        requestUri: request.url,
      );
    }
    if (token?.isCancelled == true) {
      throw RequestCancelledException(token!.reason ?? 'cancelled');
    }
    final Future<_UploadResponse> requestFuture =
        _httpClient.send(request).then(
      (http.StreamedResponse response) async {
        await response.stream.drain<void>();
        return _UploadResponse(
          statusCode: response.statusCode,
          headers: response.headers,
          requestUri: response.request?.url ?? request.url,
        );
      },
    );
    if (token == null) return requestFuture;
    return Future.any<_UploadResponse>(<Future<_UploadResponse>>[
      requestFuture,
      token.whenCancelled.then<_UploadResponse>(
        (String reason) => throw RequestCancelledException(reason),
      ),
    ]);
  }

  int _readOffset(_UploadResponse response, int fallback) {
    if ((response.statusCode < 200 || response.statusCode >= 300) &&
        response.statusCode != 308) {
      throw http.ClientException(
        'Resumable upload failed with HTTP ${response.statusCode}.',
        response.requestUri,
      );
    }
    String? raw;
    for (final MapEntry<String, String> entry in response.headers.entries) {
      if (entry.key.toLowerCase() == 'x-upload-offset') {
        raw = entry.value;
        break;
      }
    }
    if (raw == null) {
      throw FormatException(
        'Resumable upload responses must include X-Upload-Offset.',
      );
    }
    return int.tryParse(raw) ??
        (throw FormatException(
          'X-Upload-Offset must be an integer, got "$raw".',
        ));
  }

  void _throwIfCancelled(CancelToken? token) {
    if (token?.isCancelled == true) {
      throw RequestCancelledException(token!.reason ?? 'cancelled');
    }
  }
}

class _UploadResponse {
  const _UploadResponse({
    required this.statusCode,
    required this.headers,
    required this.requestUri,
  });

  final int statusCode;
  final Map<String, String> headers;
  final Uri requestUri;
}
