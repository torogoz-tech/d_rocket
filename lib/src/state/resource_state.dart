import 'resource_status.dart';
import '../rest/rest_problem_details.dart';

/// Immutable state emitted by a [ResourceController].
class ResourceState<T> {
  const ResourceState({
    required this.status,
    this.value,
    this.previousValue,
    this.error,
    this.problem,
    this.fieldErrors = const <String, List<String>>{},
    this.stackTrace,
    this.hasValue = false,
    this.hasPreviousValue = false,
    this.operationId,
    this.startedAt,
    this.completedAt,
    this.retryCount = 0,
    this.isStale = false,
  });

  final ResourceStatus status;
  final T? value;

  /// The value replaced by the current transition, when one was available.
  final T? previousValue;
  final Object? error;

  /// RFC 9457 problem details when the error came from an HTTP response.
  final RestProblemDetails? problem;

  /// Validation errors keyed by stable request field path.
  final Map<String, List<String>> fieldErrors;
  final StackTrace? stackTrace;
  final bool hasValue;

  /// Distinguishes an absent previous value from a previous value of `null`.
  final bool hasPreviousValue;
  final int? operationId;
  final DateTime? startedAt;
  final DateTime? completedAt;
  final int retryCount;
  final bool isStale;

  bool get hasError => error != null;

  ResourceState<T> copyWith({
    Object? status = _unset,
    Object? value = _unset,
    Object? previousValue = _unset,
    Object? error = _unset,
    Object? problem = _unset,
    Map<String, List<String>>? fieldErrors,
    Object? stackTrace = _unset,
    bool? hasValue,
    bool? hasPreviousValue,
    Object? operationId = _unset,
    Object? startedAt = _unset,
    Object? completedAt = _unset,
    int? retryCount,
    bool? isStale,
  }) {
    return ResourceState<T>(
      status:
          identical(status, _unset) ? this.status : status! as ResourceStatus,
      value: identical(value, _unset) ? this.value : value as T?,
      previousValue: identical(previousValue, _unset)
          ? this.previousValue
          : previousValue as T?,
      error: identical(error, _unset) ? this.error : error,
      problem: identical(problem, _unset)
          ? this.problem
          : problem as RestProblemDetails?,
      fieldErrors: fieldErrors ?? this.fieldErrors,
      stackTrace: identical(stackTrace, _unset)
          ? this.stackTrace
          : stackTrace as StackTrace?,
      hasValue: hasValue ?? this.hasValue,
      hasPreviousValue: hasPreviousValue ?? this.hasPreviousValue,
      operationId: identical(operationId, _unset)
          ? this.operationId
          : operationId as int?,
      startedAt: identical(startedAt, _unset)
          ? this.startedAt
          : startedAt as DateTime?,
      completedAt: identical(completedAt, _unset)
          ? this.completedAt
          : completedAt as DateTime?,
      retryCount: retryCount ?? this.retryCount,
      isStale: isStale ?? this.isStale,
    );
  }

  static const Object _unset = Object();
}
