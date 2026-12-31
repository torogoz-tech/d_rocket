import 'rest_transfer_progress.dart';
import 'rest_transfer_progress_callback.dart';

/// A chunked request body for large REST uploads.
class RestStreamingBody {
  RestStreamingBody({
    required Stream<List<int>> chunks,
    this.totalBytes,
    this.contentType,
    this.onProgress,
  }) : chunks = _track(chunks, totalBytes, onProgress);

  final Stream<List<int>> chunks;
  final int? totalBytes;
  final String? contentType;
  final RestTransferProgressCallback? onProgress;

  static Stream<List<int>> _track(
    Stream<List<int>> source,
    int? totalBytes,
    RestTransferProgressCallback? onProgress,
  ) {
    int sent = 0;
    return source.map((List<int> chunk) {
      sent += chunk.length;
      onProgress?.call(
        RestTransferProgress(sentBytes: sent, totalSentBytes: totalBytes),
      );
      return chunk;
    });
  }
}
