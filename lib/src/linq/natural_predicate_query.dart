import 'expr.dart';
import 'i_query_provider.dart';
import 'i_queryable.dart';

/// In-memory predicate pipeline used by the natural closure LINQ API.
class NaturalPredicateQueryable<T> extends IQueryable<T> {
  NaturalPredicateQueryable({
    required IQueryable<T> source,
    required bool Function(T) predicate,
  })  : _source = source,
        _predicate = predicate;

  final IQueryable<T> _source;
  final bool Function(T) _predicate;

  IQueryable<T> and(bool Function(T) predicate) => NaturalPredicateQueryable<T>(
        source: _source,
        predicate: (T item) => _predicate(item) && predicate(item),
      );

  IQueryable<T> or(bool Function(T) predicate) => NaturalPredicateQueryable<T>(
        source: _source,
        predicate: (T item) => _predicate(item) || predicate(item),
      );

  @override
  IQueryProvider get provider => _source.provider;

  @override
  Expr? get expression => null;

  @override
  Iterator<T> get iterator => _source.where(_predicate).iterator;
}
