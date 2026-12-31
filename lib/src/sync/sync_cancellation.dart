import '../rest/cancel_token.dart';
import 'sync_cancelled_exception.dart';

/// Cancellation helpers shared by the sync orchestrator and providers.
class SyncCancellation {
  /// Throws when [token] has already been cancelled.
  static void throwIfCancelled(CancelToken? token) {
    if (token?.isCancelled ?? false) {
      throw SyncCancelledException(token!.reason ?? 'sync cancelled');
    }
  }

  /// Waits for [duration], unless [token] is cancelled first.
  static Future<void> delay(Duration duration, CancelToken? token) async {
    throwIfCancelled(token);
    if (token == null) {
      await Future<void>.delayed(duration);
      return;
    }
    await Future.any<void>(<Future<void>>[
      Future<void>.delayed(duration),
      token.whenCancelled.then<void>(
        (String reason) => throw SyncCancelledException(reason),
      ),
    ]);
  }

  /// Awaits [operation], interrupting the wait when [token] is cancelled.
  static Future<T> race<T>(Future<T> operation, CancelToken? token) async {
    throwIfCancelled(token);
    if (token == null) return operation;
    return Future.any<T>(<Future<T>>[
      operation,
      token.whenCancelled.then<T>(
        (String reason) => throw SyncCancelledException(reason),
      ),
    ]);
  }
}
