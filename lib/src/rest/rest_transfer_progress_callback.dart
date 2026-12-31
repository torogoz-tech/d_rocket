import 'rest_transfer_progress.dart';

/// Receives upload or download transfer progress snapshots.
typedef RestTransferProgressCallback = void Function(
  RestTransferProgress progress,
);
