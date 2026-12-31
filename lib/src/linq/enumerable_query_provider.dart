import 'expr.dart';
import 'enumerable_query.dart';
import 'i_query_provider.dart';
import 'i_queryable.dart';

/// The default in-memory provider. Singleton.
///
/// Use [EnumerableQueryProvider.instance] to obtain it.
class EnumerableQueryProvider implements IQueryProvider {
  EnumerableQueryProvider._([Iterable<Object?>? source]) : _source = source;

  static final EnumerableQueryProvider instance = EnumerableQueryProvider._();

  final Iterable<Object?>? _source;

  /// Creates a provider bound to an in-memory source.
  ///
  /// The singleton remains available for scalar expression evaluation. A
  /// source-bound provider is required when [createQuery] has to materialize
  /// a predicate expression against a sequence.
  factory EnumerableQueryProvider.from(Iterable<Object?> source) {
    return EnumerableQueryProvider._(source);
  }

  @override
  IQueryable<T> createQuery<T>(Expr expression) {
    final Iterable<Object?> source = _source ??
        (throw StateError(
          'A source-bound EnumerableQueryProvider is required for createQuery.',
        ));
    if (expression is! LambdaExpr || expression.params.length != 1) {
      throw ArgumentError(
        'createQuery requires a single-parameter LambdaExpr.',
      );
    }
    final String parameter = expression.params.single.name;
    return EnumerableQuery<T>(
      source
          .where(
            (Object? item) =>
                expression.body.eval(<String, Object?>{
                  parameter: item,
                }) ==
                true,
          )
          .cast<T>(),
    );
  }

  @override
  TResult execute<TResult>(Expr expression) {
    final Object? value = expression.eval(const <String, Object?>{});
    return value as TResult;
  }
}
