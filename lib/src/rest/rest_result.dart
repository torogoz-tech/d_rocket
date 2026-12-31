import 'error.dart';
import 'rest_problem_details.dart';

/// An opt-in typed outcome for REST operations.
///
/// Existing d_rocket APIs continue to throw [RestException]. This wrapper is
/// useful at an application boundary that prefers explicit success/failure
/// handling without losing HTTP problem details.
class RestResult<T> {
  const RestResult._({this.value, this.error, required this.hasValue});

  /// Captures a successful or failed asynchronous REST operation.
  static Future<RestResult<T>> capture<T>(
      Future<T> Function() operation) async {
    try {
      return RestResult<T>._(value: await operation(), hasValue: true);
    } on RestException catch (error) {
      return RestResult<T>._(error: error, hasValue: false);
    } on Object catch (error) {
      return RestResult<T>._(
        error: NetworkException(
          'REST operation failed: $error',
          cause: error,
        ),
        hasValue: false,
      );
    }
  }

  final T? value;
  final RestException? error;
  final bool hasValue;

  bool get isSuccess => error == null;
  bool get isFailure => error != null;

  RestProblemDetails? get problem {
    final RestException? current = error;
    return current is RestHttpException ? current.problem : null;
  }

  T requireValue() {
    final T? current = value;
    if (error != null) throw error!;
    if (!hasValue) {
      throw StateError('Successful RestResult has no value.');
    }
    return current as T;
  }
}
