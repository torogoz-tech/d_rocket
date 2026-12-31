/// The `where_` LINQ operator (filter).
///
/// `where_` is suffixed with an underscore to avoid clashing with
/// [Iterable.where] from `dart:core`. The user-facing name will be
/// `where` once Dart supports better namespace separation (or once
/// we move to a separate imports model).
///
/// In `where_` accepts a [LambdaExpr] with exactly one
/// parameter. The body is evaluated against each element; elements
/// for which it returns `true` are kept.
///
/// In (SQLite), the same [Expr] tree is translated to a SQL
/// `WHERE` clause instead of being evaluated in memory.
library;

import '../expr.dart';
import '../i_query_provider.dart';
import '../i_queryable.dart';
import '../natural_predicate_query.dart';
// (unused: ../enumerable_query.dart)

/// The `where_` LINQ operator.
extension WhereOp<T> on IQueryable<T> {
  /// Filters the queryable to elements for which [predicate] returns
  /// `true`. The [predicate] must be a single-parameter [LambdaExpr].
  ///
  /// Example:
  ///
  /// ```dart
  /// final adults = users
  /// .asQueryable
  /// .where_(Expr.lambda(
  /// [Expr.param('u')],
  /// Expr.binary('>',
  /// Expr.member(Expr.param('u'), 'age'),
  /// Expr.const_(18)),
  ///))
  /// .toList;
  /// ```
  IQueryable<T> where_(Object predicate) {
    if (predicate is bool Function(T)) {
      return NaturalPredicateQueryable<T>(
        source: this,
        predicate: predicate,
      );
    }
    if (predicate is! LambdaExpr) {
      throw ArgumentError(
        'where_ predicate must be a LambdaExpr, got ${predicate.runtimeType}',
      );
    }
    final lambda = predicate;
    if (lambda.params.length != 1) {
      throw ArgumentError(
        'where_ predicate must take exactly 1 parameter, got '
        '${lambda.params.length}',
      );
    }
    return _FilteredEnumerableQuery<T>(this, lambda);
  }

  /// Appends an AND predicate using the natural closure syntax.
  ///
  /// An [Expr] is composed into the expression tree. A closure is evaluated
  /// by the in-memory provider.
  IQueryable<T> and_(Object predicate) {
    if (predicate is bool Function(T)) {
      if (this is NaturalPredicateQueryable<T>) {
        return (this as NaturalPredicateQueryable<T>).and(predicate);
      }
      return NaturalPredicateQueryable<T>(
        source: this,
        predicate: predicate,
      );
    }
    if (predicate is! LambdaExpr) {
      throw ArgumentError(
        'and_ predicate must be a closure or LambdaExpr, got '
        '${predicate.runtimeType}',
      );
    }
    return where_(predicate);
  }

  /// Appends an OR predicate using the natural closure syntax.
  ///
  /// For in-memory queryables this evaluates the predicate against the
  /// current sequence. For SQL-backed queryables, [Queryable] overrides the
  /// operation and combines the SQL expression tree.
  IQueryable<T> or_(Object predicate) {
    if (predicate is bool Function(T)) {
      if (this is NaturalPredicateQueryable<T>) {
        return (this as NaturalPredicateQueryable<T>).or(predicate);
      }
      return NaturalPredicateQueryable<T>(
        source: this,
        predicate: predicate,
      );
    }
    if (predicate is! LambdaExpr) {
      throw ArgumentError(
        'or_ predicate must be a closure or LambdaExpr, got '
        '${predicate.runtimeType}',
      );
    }
    return where_(predicate);
  }
}

class _FilteredEnumerableQuery<T> extends IQueryable<T> {
  final IQueryable<T> _source;
  final LambdaExpr _predicate;

  _FilteredEnumerableQuery(this._source, this._predicate);

  @override
  IQueryProvider get provider => _source.provider;

  @override
  Expr? get expression => null; // built-up expression tree; Fase 2+.

  @override
  Iterator<T> get iterator {
    final paramName = _predicate.params.first.name;
    final body = _predicate.body;
    return _source
        .where((item) => body.eval({paramName: item}) == true)
        .iterator;
  }
}
