/// The `join_` and `groupJoin_` LINQ operators (relational joins).
///
/// * `join_(inner, outerKey, innerKey, resultSelector)` — INNER JOIN.
/// Produces a flat sequence of joined pairs.
/// * `groupJoin_(inner, outerKey, innerKey, resultSelector)` — LEFT
/// OUTER JOIN grouped by outer key. Each outer element is paired
/// with the list of matching inner elements (possibly empty).
///
/// Both are terminal-ish: they materialize the inner sequence
/// once (for an index lookup), then stream the joined results.
library;

import '../expr.dart';
import '../i_query_provider.dart';
import '../i_queryable.dart';

extension JoinOp<TOuter> on IQueryable<TOuter> {
  /// INNER JOIN: pairs each element of this queryable with elements of
  /// [inner] whose key matches the outer element's key.
  ///
  /// Parameters:
  ///
  /// * [inner] — the right-hand side of the join.
  /// * [outerKeySelector] — extracts the join key from each
  /// [TOuter] element. Single-parameter [LambdaExpr].
  /// * [innerKeySelector] — extracts the join key from each
  /// [TInner] element. Single-parameter [LambdaExpr].
  /// * [resultSelector] — combines the matched outer and inner
  /// elements into the result. Two-parameter [LambdaExpr]:
  /// `(o, i) => r`.
  ///
  /// Example:
  ///
  /// ```dart
  /// // SELECT u.id, p.title
  /// // FROM users u JOIN posts p ON p.userId = u.id
  /// final pairs = users.asQueryable.join_`<User, Post, int, String>`(
  /// inner: posts.asQueryable,
  /// outerKeySelector: Expr.lambda(
  /// [Expr.param('u')],
  /// Expr.member(Expr.param('u'), 'id'),
  ///),
  /// innerKeySelector: Expr.lambda(
  /// [Expr.param('p')],
  /// Expr.member(Expr.param('p'), 'userId'),
  ///),
  /// resultSelector: Expr.lambda(
  /// [Expr.param('u'), Expr.param('p')],
  /// Expr.binary(
  /// '+',
  /// Expr.binary(
  /// '+',
  /// Expr.member(Expr.param('u'), 'name'),
  /// Expr.const_(' wrote '),
  ///),
  /// Expr.member(Expr.param('p'), 'title'),
  ///),
  ///),
  ///);
  /// ```
  IQueryable<TResult> join_<TInner, TKey, TResult>({
    required IQueryable<TInner> inner,
    required Object outerKeySelector,
    required Object innerKeySelector,
    required Object resultSelector,
  }) {
    if (outerKeySelector is TKey Function(TOuter) &&
        innerKeySelector is TKey Function(TInner) &&
        resultSelector is TResult Function(TOuter, TInner)) {
      return _ClosureJoinEnumerableQuery<TOuter, TInner, TKey, TResult>(
        this,
        inner,
        outerKeySelector,
        innerKeySelector,
        resultSelector,
      );
    }
    return _JoinEnumerableQuery<TOuter, TInner, TKey, TResult>(
      this,
      inner,
      _requireKey('join_', outerKeySelector as Expr),
      _requireKey('join_', innerKeySelector as Expr),
      _requireResult('join_', resultSelector as Expr, 2),
    );
  }

  /// LEFT OUTER JOIN: each outer element is paired with a list of
  /// matching inner elements (the list is empty if no match).
  ///
  /// Parameters:
  ///
  /// * [inner] — the right-hand side of the join.
  /// * [outerKeySelector] — single-parameter [LambdaExpr].
  /// * [innerKeySelector] — single-parameter [LambdaExpr].
  /// * [resultSelector] — three-parameter [LambdaExpr]:
  /// `(o, inners, k) => r` where `inners` is a `List<TInner>`.
  IQueryable<TResult> groupJoin_<TInner, TKey, TResult>({
    required IQueryable<TInner> inner,
    required Object outerKeySelector,
    required Object innerKeySelector,
    required Object resultSelector,
  }) {
    if (outerKeySelector is TKey Function(TOuter) &&
        innerKeySelector is TKey Function(TInner) &&
        resultSelector is TResult Function(TOuter, Iterable<TInner>, TKey)) {
      return _ClosureGroupJoinEnumerableQuery<TOuter, TInner, TKey, TResult>(
        this,
        inner,
        outerKeySelector,
        innerKeySelector,
        resultSelector,
      );
    }
    return _GroupJoinEnumerableQuery<TOuter, TInner, TKey, TResult>(
      this,
      inner,
      _requireKey('groupJoin_', outerKeySelector as Expr),
      _requireKey('groupJoin_', innerKeySelector as Expr),
      _requireResult('groupJoin_', resultSelector as Expr, 3),
    );
  }
}

class _ClosureJoinEnumerableQuery<TOuter, TInner, TKey, TResult>
    extends IQueryable<TResult> {
  _ClosureJoinEnumerableQuery(
    this._outer,
    this._inner,
    this._outerKey,
    this._innerKey,
    this._result,
  );

  final IQueryable<TOuter> _outer;
  final IQueryable<TInner> _inner;
  final TKey Function(TOuter) _outerKey;
  final TKey Function(TInner) _innerKey;
  final TResult Function(TOuter, TInner) _result;

  @override
  IQueryProvider get provider => _outer.provider;

  @override
  Expr? get expression => null;

  @override
  Iterator<TResult> get iterator => _items().iterator;

  Iterable<TResult> _items() sync* {
    final Map<TKey, List<TInner>> index = <TKey, List<TInner>>{};
    for (final TInner item in _inner) {
      index.putIfAbsent(_innerKey(item), () => <TInner>[]).add(item);
    }
    for (final TOuter outer in _outer) {
      final List<TInner> matches = index[_outerKey(outer)] ?? <TInner>[];
      for (final TInner inner in matches) {
        yield _result(outer, inner);
      }
    }
  }
}

class _ClosureGroupJoinEnumerableQuery<TOuter, TInner, TKey, TResult>
    extends IQueryable<TResult> {
  _ClosureGroupJoinEnumerableQuery(
    this._outer,
    this._inner,
    this._outerKey,
    this._innerKey,
    this._result,
  );

  final IQueryable<TOuter> _outer;
  final IQueryable<TInner> _inner;
  final TKey Function(TOuter) _outerKey;
  final TKey Function(TInner) _innerKey;
  final TResult Function(TOuter, Iterable<TInner>, TKey) _result;

  @override
  IQueryProvider get provider => _outer.provider;

  @override
  Expr? get expression => null;

  @override
  Iterator<TResult> get iterator => _items().iterator;

  Iterable<TResult> _items() sync* {
    final Map<TKey, List<TInner>> index = <TKey, List<TInner>>{};
    for (final TInner item in _inner) {
      index.putIfAbsent(_innerKey(item), () => <TInner>[]).add(item);
    }
    for (final TOuter outer in _outer) {
      final TKey key = _outerKey(outer);
      yield _result(outer, index[key] ?? <TInner>[], key);
    }
  }
}

// ─── join_ ───────────────────────────────────────────────────────────

class _JoinEnumerableQuery<TOuter, TInner, TKey, TResult>
    extends IQueryable<TResult> {
  final IQueryable<TOuter> _outer;
  final IQueryable<TInner> _inner;
  final LambdaExpr _outerKey;
  final LambdaExpr _innerKey;
  final LambdaExpr _result;

  _JoinEnumerableQuery(
      this._outer, this._inner, this._outerKey, this._innerKey, this._result);

  @override
  IQueryProvider get provider => _outer.provider;

  @override
  Expr? get expression => null;

  @override
  Iterator<TResult> get iterator {
    // Build the inner index once.
    final index = <Object, List<TInner>>{};
    final innerParam = _innerKey.params.first.name;
    for (final i in _inner) {
      final k = _innerKey.body.eval({innerParam: i});
      index.putIfAbsent(k as Object, () => []).add(i);
    }
    // Now stream the outer.
    final outerParam = _outerKey.params.first.name;
    final resultParams = _result.params;
    final outParam = resultParams[0].name;
    final inParam = resultParams[1].name;
    final resultBody = _result.body;
    final out = <TResult>[];
    for (final o in _outer) {
      final ok = _outerKey.body.eval({outerParam: o});
      final matches = index[ok as Object] ?? const [];
      for (final i in matches) {
        out.add(resultBody.eval({outParam: o, inParam: i}) as TResult);
      }
    }
    return out.iterator;
  }
}

// ─── groupJoin_ ──────────────────────────────────────────────────────

class _GroupJoinEnumerableQuery<TOuter, TInner, TKey, TResult>
    extends IQueryable<TResult> {
  final IQueryable<TOuter> _outer;
  final IQueryable<TInner> _inner;
  final LambdaExpr _outerKey;
  final LambdaExpr _innerKey;
  final LambdaExpr _result;

  _GroupJoinEnumerableQuery(
      this._outer, this._inner, this._outerKey, this._innerKey, this._result);

  @override
  IQueryProvider get provider => _outer.provider;

  @override
  Expr? get expression => null;

  @override
  Iterator<TResult> get iterator {
    final index = <Object, List<TInner>>{};
    final innerParam = _innerKey.params.first.name;
    for (final i in _inner) {
      final k = _innerKey.body.eval({innerParam: i});
      index.putIfAbsent(k as Object, () => []).add(i);
    }
    final outerParam = _outerKey.params.first.name;
    final resultParams = _result.params;
    final outParam = resultParams[0].name;
    final insParam = resultParams[1].name;
    final keyParam = resultParams[2].name;
    final resultBody = _result.body;
    final out = <TResult>[];
    for (final o in _outer) {
      final ok = _outerKey.body.eval({outerParam: o});
      final matches = index[ok as Object] ?? <TInner>[];
      out.add(
        resultBody.eval({
          outParam: o,
          insParam: matches,
          keyParam: ok,
        }) as TResult,
      );
    }
    return out.iterator;
  }
}

// ─── Helpers ─────────────────────────────────────────────────────────

LambdaExpr _requireKey(String opName, Expr selector) {
  if (selector is! LambdaExpr || selector.params.length != 1) {
    throw ArgumentError(
      '$opName key selectors must be single-parameter LambdaExpr, got ${selector.runtimeType}',
    );
  }
  return selector;
}

LambdaExpr _requireResult(String opName, Expr selector, int expected) {
  if (selector is! LambdaExpr) {
    throw ArgumentError(
      '$opName resultSelector must be a LambdaExpr, got ${selector.runtimeType}',
    );
  }
  final lambda = selector;
  if (lambda.params.length != expected) {
    throw ArgumentError(
      '$opName resultSelector must take exactly $expected parameter(s), '
      'got ${lambda.params.length}',
    );
  }
  return lambda;
}
