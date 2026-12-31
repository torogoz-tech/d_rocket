# Layer 3 — LINQ

`IQueryable<T>` is the framework's deferred-execution
queryable. The chain of operators is built up without
materialising intermediate results; a terminal
operator (e.g. `toList`, `firstOrDefault_`, `count_`)
triggers the actual execution. The framework ships
two providers: an in-memory one (over any
`Iterable<T>`) and a SQLite-backed one (over
`DbSet<T>`).

The `IQueryable<T>` API is built on a small
expression-tree DSL called [`Expr`](#the-expr-dsl).
Both providers consume the same tree; the in-memory
provider evaluates it against each element, the SQL
provider translates it to a `WHERE` / `ORDER BY` /
`LIMIT` clause.

---

## Table of contents

- [The underscore convention](#the-underscore-convention)
- [Quickstart](#quickstart)
- [The `IQueryable<T>` interface](#the-iqueryablet-interface)
- [The 40+ operators](#the-40-operators)
- [Two forms: natural closures and explicit AST](#two-forms-natural-closures-and-explicit-ast)
- [Natural closure API](#natural-closure-api)
- [The `Expr` DSL](#the-expr-dsl)
- [SQL injection protection](#sql-injection-protection)
- [The visitor pattern](#the-visitor-pattern)
- [Async terminals](#async-terminals)
- [API reference](#api-reference)

---

## The underscore convention

`IQueryable<T>` extends `Iterable<T>`, so the
Dart-core operators (`where`, `take`, `skip`, etc.)
are already there. To avoid clashing, every
`IQueryable<T>` operator uses a **trailing
underscore**:

- `Iterable<T>.where` returns `Iterable<T>` (sync).
- `IQueryable<T>.where_` returns `IQueryable<T>`
  (deferred).

The same convention applies to `take_`, `skip_`,
`orderBy_`, `select_`, `first_`, `firstOrDefault_`,
`single_`, `singleOrDefault_`, etc.

The convention exists because Dart does not allow
method overloading. There is a "clean" (no
underscore) version of `where` on `DbSet<T>` that
acts as a bridge from `DbSet<T>` to
`IQueryable<T>` — see [Layer 4 — ORM](07-layer-4-orm.md).

## Quickstart

```dart
import 'package:d_rocket/d_rocket.dart';

void main() {
  // Lift an Iterable to IQueryable.
  final IQueryable<int> nums = [1, 2, 3, 4, 5].asQueryable;

  // Filter.
  final IQueryable<int> big = nums.where_(
    Expr.lambda(
      <Expr>[Expr.param('n')],
      Expr.binary('>', Expr.param('n'), Expr.const_(2)),
    ),
  );

  // Project.
  final IQueryable<String> words = big.select_<String>(
    Expr.lambda(
      <Expr>[Expr.param('n')],
      Expr.call(Expr.param('n'), 'toString', <Expr>[]),
    ),
  );

  // Materialize.
  final List<String> result = words.toList();
  print(result);  // [3, 4, 5]
}
```

The runtime keeps `Expr.lambda(...)` as the explicit
SQL translation form, while the public API also accepts
typed closures for natural in-memory composition.

## Natural closure API

The public LINQ surface also accepts typed Dart closures for
the in-memory provider. This is the recommended form for
queries that are intentionally evaluated in memory:

```dart
final result = users
    .where_((User user) => user.active)
    .and_((User user) => user.age >= 18)
    .or_((User user) => user.role == 'admin')
    .orderBy_((User user) => user.name)
    .thenByDescending_((User user) => user.createdAt)
    .select_<String>((User user) => user.name)
    .toList_();
```

The same closure form is available for projections,
ordering, grouping, joins, `selectMany_`, aggregates,
quantifiers, element operators, `takeWhile_`,
`skipWhile_`, `toMap_`, and `toLookup_`. These closures execute lazily
against the current provider.

For SQLite, a closure is an in-memory fallback unless the
d_rocket builder/transformer has converted the supported
expression-bodied closure to the internal expression tree.
The generated tree is then translated to parameterized SQL.
This distinction is intentional: Dart cannot inspect an
arbitrary closure at runtime. d_rocket never claims that a
normal closure is automatically SQL-translatable.

`Expr.lambda(...)` remains available for generated code,
advanced providers, and compatibility. It is not required
for normal in-memory LINQ usage.

## SQL injection protection

The SQLite LINQ provider separates SQL structure from
runtime values:

- Filter, projection and method-call values are emitted as
  bound parameters (`?`) and never concatenated into SQL.
- Generated table names, column names and aliases are
  validated as conservative SQL identifiers before they can
  be interpolated.
- Quotes, comments, separators, whitespace and multi-statement
  payloads are rejected as identifiers.

For example, a value containing SQL syntax remains data:

```dart
final query = users.where_(Expr.lambda(
  <Expr>[Expr.param('u')],
  Expr.binary(
    '==',
    Expr.member(Expr.param('u'), 'name'),
    Expr.const_("' OR 1=1 --"),
  ),
));
```

The generated fragment is equivalent to
`(name = ?)` with the suspicious string in `binds`.
It is never inserted into the SQL text.

`SqliteQuery.select` and `SqliteQuery.execute` remain an
advanced raw-SQL escape hatch. They reject empty input and
multiple statements, but callers must still parameterize any
dynamic values passed to those APIs. LINQ-generated SQL does
not use that escape hatch for filters or model metadata.

## The `IQueryable<T>` interface

```dart
abstract class IQueryable<T> extends Iterable<T> {
  IQueryProvider get provider;
  Expr? get expression;
}
```

A queryable carries two pieces of metadata:
- `provider` — the `IQueryProvider` that will execute
  the query.
- `expression` — the head of the expression tree, or
  `null` for a raw source (e.g. `users.asQueryable`
  with no operator applied).

Most user code never reads these directly; they are
the framework's plumbing.

Lifting a non-queryable `Iterable` to a queryable:

```dart
extension ToQueryableExtension<T> on Iterable<T> {
  IQueryable<T> asQueryable() => EnumerableQuery<T>(this);
}
```

`asQueryable()` is the entry point. The conversion
is cheap — no elements are iterated until a
terminal operator runs.

## The 40+ operators

`IQueryable<T>` ships with around 40 operators
across nine categories. They are implemented as
**extension methods** in `lib/src/linq/operators/`,
one file per category.

### Filter

| Operator | Signature | Behavior |
|---|---|---|
| `where_(predicate)` | `IQueryable<T> where_(Object predicate)` | Accepts a typed closure for in-memory evaluation or a single-parameter `LambdaExpr` for provider translation. |
| `ofType_<TResult>()` | `IQueryable<TResult> ofType_<TResult>()` | Keep elements whose runtime type is a subtype of `TResult`. |
| `takeWhile_(predicate)` | `IQueryable<T> takeWhile_(Object predicate)` | Accepts a typed closure or a single-parameter `LambdaExpr`; take from the start while the predicate holds. |
| `skipWhile_(predicate)` | `IQueryable<T> skipWhile_(Object predicate)` | Accepts a typed closure or a single-parameter `LambdaExpr`; keep from the first `false` element. |

### Project

| Operator | Signature | Behavior |
|---|---|---|
| `select_<TResult>(selector)` | `IQueryable<TResult> select_<TResult>(Object selector)` | Accepts a typed closure for in-memory projection or a single-parameter `LambdaExpr` for provider translation. |

### Page

| Operator | Signature | Behavior |
|---|---|---|
| `take_(count)` | `IQueryable<T> take_(int count)` | First `count` elements. |
| `skip_(count)` | `IQueryable<T> skip_(int count)` | Skip the first `count` elements. |

### Order

| Operator | Signature | Behavior |
|---|---|---|
| `orderBy_(keySelector)` | `IQueryable<T> orderBy_(Object keySelector)` | Accepts a typed closure or a `LambdaExpr`; ascending sort by the selector's value. |
| `orderByDescending_(keySelector)` | `IQueryable<T> orderByDescending_(Object keySelector)` | Accepts a typed closure or a `LambdaExpr`; descending sort by the selector's value. |
| `thenBy_(keySelector)` | `IQueryable<T> thenBy_(Object keySelector)` | Accepts a typed closure or a `LambdaExpr`; secondary ascending sort. |
| `thenByDescending_(keySelector)` | `IQueryable<T> thenByDescending_(Object keySelector)` | Accepts a typed closure or a `LambdaExpr`; secondary descending sort. |
| `reverse_()` | `IQueryable<T> reverse_()` | Inverts the order of the elements. SQL: flips the ASC/DESC on each existing `ORDER BY` key in `_buildSelect` (portable across engines). **Requires a preceding `orderBy_()` or `orderByDescending_()`** — throws `StateError` at `toListAsync_()` time otherwise. Composable with `thenBy_` / `thenByDescending_` (all keys are flipped). |

The sort materialises the source (no streaming sort
in the in-memory provider). The SQL provider emits
`ORDER BY a ASC, b DESC`.

### Set

| Operator | Signature | Behavior |
|---|---|---|
| `concat_(other)` | `IQueryable<T> concat_(IQueryable<T> other)` | Elements of `this` followed by elements of `other`. |
| `union_(other)` | `IQueryable<T> union_(IQueryable<T> other)` | Set union (deduplicated; preserves first-occurrence order of both sides). |
| `intersect_(other)` | `IQueryable<T> intersect_(IQueryable<T> other)` | Set intersection. |
| `except_(other)` | `IQueryable<T> except_(IQueryable<T> other)` | Set difference. |
| `distinct_()` | `IQueryable<T> distinct_()` | Deduplicate (using Dart's `==` / `hashCode`). |

### Quantifier

| Operator | Signature | Behavior |
|---|---|---|
| `any_({where})` | `bool any_({Object? where})` | `true` if at least one element exists, or if at least one element satisfies the optional closure or `LambdaExpr` predicate. Short-circuits. |
| `all_(predicate)` | `bool all_(Object predicate)` | Accepts a typed closure or a `LambdaExpr`; `true` if every element satisfies the predicate. |
| `allAsync_(predicate)` | `Future<bool> allAsync_(Object predicate)` | Async variant of `all_`; accepts a typed closure or a `LambdaExpr`. |
| `contains_(value)` | `bool contains_(T value)` | `true` if `value` is an element of the source (using `==` / `hashCode`). |

The `any_` two-form dispatch is via the `where:`
named parameter, because Dart does not allow method
overloading. `allAsync_` is preferred for async-only
providers; `all_` remains available for synchronous and
in-memory queries.

### Aggregate

| Operator | Signature | Behavior |
|---|---|---|
| `count_({where})` | `int count_({Object? where})` | Number of elements. With `where:`, accepts a closure or `LambdaExpr` and counts only matching elements. |
| `longCount_({where})` | `int longCount_({Object? where})` | Same as `count_` (kept for C# naming parity). |
| `sum_(selector)` | `num sum_(Object selector)` | Accepts a typed closure or a `LambdaExpr`; selector must return `num`. |
| `average_(selector)` | `double average_(Object selector)` | Accepts a typed closure or a `LambdaExpr`; throws `StateError` on an empty source. |
| `min_(selector)` | `Object? min_(Object selector)` | Accepts a typed closure or a `LambdaExpr`; returns the smallest value. |
| `max_(selector)` | `Object? max_(Object selector)` | Accepts a typed closure or a `LambdaExpr`; returns the largest value. |
| `aggregate_<TResult>({seed, func})` | `TResult aggregate_<TResult>({required TResult seed, required Object func})` | Accepts a two-argument closure or `LambdaExpr` `(acc, x) => nextAcc`. |

### Element

| Operator | Signature | Behavior |
|---|---|---|
| `first_({where})` | `T first_({Object? where})` | First element, optionally matching a closure or `LambdaExpr`. |
| `firstOrDefault_({where})` | `T? firstOrDefault_({Object? where})` | First matching element or `null`. |
| `single_({where})` | `T single_({Object? where})` | Exactly one matching element. Throws if 0 or 2+. |
| `singleOrDefault_({where})` | `T? singleOrDefault_({Object? where})` | Zero or one matching element, else `null`. |
| `elementAt_(index)` | `T elementAt_(int index)` | Element at `index`. Throws `RangeError` on out-of-range. |
| `elementAtOrDefault_(index)` | `T? elementAtOrDefault_(int index)` | Element at `index`, or `null`. |

The `first_` and `single_` (and `*OrDefault` variants)
use a named `where:` parameter to disambiguate the
no-arg and predicate forms.

> **Note:** `last_` and `lastOrDefault_` do not
> exist in 2.0.0. The element operators are
> forward-only; if the order matters, append an
> `orderByDescending_(...)` (or `reverse_()` after
> `orderBy_`) before `first_`. Similarly,
> `singleAsync_` does not exist; use the sync
> `single_` against an `IQueryable` materialised
> from the async source via `toListAsync_()`.

### Convert

| Operator | Signature | Behavior |
|---|---|---|
| `toList_()` | `List<T> toList_()` | Materialise as a `List<T>`. (Kept for C# naming parity with `Iterable.toList`.) |
| `toSet_()` | `Set<T> toSet_()` | Materialise as a `Set<T>`. |
| `toMap_<TKey>({keySelector})` | `Map<TKey, T> toMap_<TKey>({required Object keySelector})` | Accepts a typed closure or a `LambdaExpr`; materialise as a map and throw on duplicate keys. |
| `asEnumerable_()` | `Iterable<T> asEnumerable_()` | Re-cast as a plain `Iterable<T>`. Useful at the boundary with `dart:core` collection APIs. |
| `cast_<TResult>()` | `IQueryable<TResult> cast_<TResult>()` | Cast each element to `TResult`. Throws `TypeError` on mismatch. |

### Group & join

| Operator | Signature | Behavior |
|---|---|---|
| `groupBy_<TKey>({keySelector})` | `IQueryable<IGrouping<TKey, T>> groupBy_<TKey>({required Object keySelector})` | Accepts a typed closure or a `LambdaExpr`; groups by selector. |
| `join_<TInner, TKey, TResult>({inner, outerKeySelector, innerKeySelector, resultSelector})` | `IQueryable<TResult> join_<...>(...)` | INNER JOIN. `resultSelector` is a 2-parameter `LambdaExpr` `(outer, inner) => result`. |
| `groupJoin_<TInner, TKey, TResult>({inner, outerKeySelector, innerKeySelector, resultSelector})` | `IQueryable<TResult> groupJoin_<...>(...)` | LEFT OUTER JOIN. `resultSelector` is a 3-parameter `LambdaExpr` `(outer, inners, key) => result` where `inners` is a `List<TInner>`. |

### Lookup

| Operator | Signature | Behavior |
|---|---|---|
| `toLookup_<TKey>({keySelector})` | `ILookup<TKey, T> toLookup_<TKey>({required Object keySelector})` | Accepts a typed closure or a `LambdaExpr`; builds a multi-valued dictionary. **Sync terminal**. |
| `toLookupAsync_<TKey>({keySelector})` | `Future<ILookup<TKey, T>> toLookupAsync_<TKey>({required Object keySelector})` | Async terminal variant accepting a typed closure or a `LambdaExpr`. |

`ILookup` is the `toDictionary` / `toLookup` of C#
LINQ — like a `Map<TKey, List<T>>` with explicit
"key may map to zero values" semantics.

### Combine & compare

| Operator | Signature | Behavior |
|---|---|---|
| `zip_<TInner>(other)` | `List<(T, TInner)> zip_<TInner>(IQueryable<TInner> other)` | Element-wise combine of `this` and `other`. Returns a list of `(T, TInner)` pairs, stopping at the shorter of the two. **Sync terminal** — materialises both sides via `toList_()`. |
| `zipAsync_<TInner, R>(other, combiner)` | `Future<List<R>> zipAsync_<TInner, R>(IQueryable<TInner> other, R Function(T, TInner) combiner)` | Async terminal variant of `zip_<TInner>`. The `combiner` is a function `(left, right) => R`; it materialises both sides via `toListAsync_()`. |
| `sequenceEqual_<TInner>(other, {equals})` | `bool sequenceEqual_<TInner>(IQueryable<TInner> other, {bool Function(T, TInner)? equals})` | Returns `true` if the source and `other` have the same length and all corresponding elements are equal (per the optional `equals` comparator; defaults to `==`). **Sync terminal**. |
| `sequenceEqualAsync_<TInner>(other, {equals})` | `Future<bool> sequenceEqualAsync_<TInner>(IQueryable<TInner> other, {bool Function(T, TInner)? equals})` | Async terminal variant of `sequenceEqual_<TInner>`. |
| `defaultIfEmpty_(defaultValue)` | `Queryable<T> defaultIfEmpty_(T defaultValue)` | Returns a `Queryable<T>` that materialises to `[defaultValue]` if the source is empty, or the source itself otherwise. Implemented as a `Queryable<T>` subclass that delegates the SQL emission to the source and applies the default-if-empty logic in `toListAsync_` (and via the iterator for the sync path). |

## Two forms: natural closures and explicit AST

Every operator accepts the natural closure form when it
is evaluated in memory. Operators that can be pushed into
SQLite also accept an `Expr` value, built explicitly with
the [`Expr` DSL](#the-expr-dsl) factories. The user chooses
the execution boundary deliberately:

| Operator | Argument | Example |
|---|---|---|
| `where_` | closure or `Expr` | `.where_((b) => b.name == 'Name')` or the `Expr.lambda(...)` form |
| `select_<TResult>` | closure or `Expr` | `.select_<String>((b) => b.title)` or the `Expr.lambda(...)` form |
| `orderBy_` / `orderByDescending_` | closure or `Expr` | `.orderByDescending_((b) => b.price)` or the `Expr.lambda(...)` form |
| `take_` / `skip_` | `int` (no Expr) | `.take_(3)`, `.skip_(10)` |
| `groupBy_<TKey>` | closure or `Expr` | `.groupBy_<int>(keySelector: (b) => b.authorId)` or the `Expr.lambda(...)` form |
| `join_<...>` | three `Expr`s (all required to be single-param `LambdaExpr`s) | `.join_<Author,int,String>(inner: q, outerKeySelector: Expr.lambda([Expr.param('b')], Expr.member(Expr.param('b'), 'authorId')), innerKeySelector: Expr.lambda([Expr.param('a')], Expr.member(Expr.param('a'), 'id')), resultSelector: Expr.lambda([Expr.param('b'), Expr.param('a')], Expr.binary('+', Expr.binary('+', Expr.member(Expr.param('a'), 'name'), Expr.const_(': ')), Expr.member(Expr.param('b'), 'title'))))` |
| `groupJoin_<...>` | three `Expr`s (resultSelector is a 3-param `LambdaExpr`) | (same shape, resultSelector takes `(o, i, k)`) |
| `sum_` / `average_` | closure or `Expr` | `.sum_((b) => b.price)` or the `Expr.lambda(...)` form |
| `min_` / `max_` | closure or `Expr` | `.min_((b) => b.year)` or the `Expr.lambda(...)` form |
| `count_({where})` | closure or `Expr` | `.count_()` or `.count_(where: (b) => b.active)` |
| `first_({where})` / `firstOrDefault_({where})` | closure or `Expr` | `.first_(where: (b) => b.active)` or the `Expr.lambda(...)` form |
| `aggregate_<TResult>({seed, func})` | closure or `Expr` | `func: (acc, value) => acc + value` or the `Expr.lambda(...)` form |

### Why does SQLite still need an AST for push-down?

Dart does not have C#-style expression trees. A
Dart closure `(b) => b.name == 'Name'` is
compiled to native bytecode at the call site; the
runtime cannot read its AST. That means a closure
form *cannot* be pushed down to SQL by the
SQLite provider: the in-memory provider would
have to iterate the source and evaluate the
closure in Dart, defeating the purpose of having a
SQL provider at all.

`d_rocket` therefore carries both forms: closures are the
concise natural API for memory evaluation, and the AST form is
the canonical provider-agnostic representation for SQL push-down. The
AST self-evaluates (the in-memory provider calls
`expr.eval(ctx)` directly) and translates to SQL
(the SQLite provider walks the tree and emits
`WHERE` / `ORDER BY` / `LIMIT` fragments). The
trade-off is verbosity: the user has to build the
tree by hand.

### When to use which builder

The `Expr` DSL has named factories for every
common shape:

- `Expr.lambda(params, body)` for a lambda.
- `Expr.binary(op, left, right)` for `+`, `-`,
  `*`, `/`, `%`, `==`, `!=`, `<`, `<=`, `>`,
  `>=`, `&&`, `||`.
- `Expr.unary(op, operand)` for `!`, unary `-`.
- `Expr.member(target, name)` for field access.
- `Expr.call(target, method, args)` for method
  calls.
- `Expr.const_(value)` for a literal.
- `Expr.param(name)` for a parameter reference.
- `Expr.ternary({cond, thenBranch, elseBranch})`
  for `cond ? a : b`.
- `Expr.coalesce(left, right)` for `a ?? b`.
- `Expr.nullSafe(target, member)` for `a?.b`.
- `Expr.aggregate(function, selector:, distinct:)`
  for `sum`, `avg`, `min`, `max`, `count`.
- `Expr.groupBy({keySelector, ...})` for `groupBy`.
- `Expr.join({...})` for join trees.
- `Expr.list([...])`, `Expr.map([...])` for
  literals.

The single common gotcha: when building a
two-parameter lambda (for `join_` /
`groupJoin_` / `aggregate_`), the runtime's
`LambdaExpr.eval` currently supports the
single-parameter form directly. For multi-param
lambdas, the operator extracts the body
(`_collectionSelector.body`) and evaluates it
against a context built from the two param names.
This is transparent to the user; the operators
do the right thing automatically.

---

## The `Expr` DSL

The `Expr` class is the canonical query language.
It's a sealed root with a set of static factory
methods and concrete subclasses for each node type.

```dart
sealed class Expr {
  const Expr();
  R accept<R>(ExprVisitor<R> visitor);
  Object? eval(Map<String, Object?> ctx);
  String toString();

  // ─── Static factories ──────────────────────────────────────

  static const Expr null_;                                 // The constant `null`.
  static Expr const_(Object? value);                      // Any constant value.
  static Expr param(String name);                         // A parameter reference.
  static Expr lambda(List<Expr> params, Expr body);       // A lambda.
  static Expr binary(String op, Expr left, Expr right);   // Binary op: + - * / % == != < <= > >= && ||.
  static Expr unary(String op, Expr operand);             // Unary op: ! -.
  static Expr member(Expr target, String name);           // Field access: target.name.
  static Expr call(Expr target, String method, List<Expr> args);  // Method call.
  static Expr list(List<Expr> items);                     // List literal.
  static Expr map(List<MapEntry<Expr, Expr>> entries);    // Map literal.
  static Expr ternary({required Expr cond, required Expr thenBranch, required Expr elseBranch});  // `cond ? a : b`.
  static Expr coalesce(Expr left, Expr right);            // `a ?? b`. Translates to SQL `COALESCE`.
  static Expr nullSafe(Expr target, String member);       // `a?.b`. Translates to SQL via `CASE WHEN a IS NULL THEN NULL ELSE …`.
  static Expr aggregate(String function, {required Expr selector, bool distinct = false});
  static Expr groupBy({required Expr keySelector, Expr? elementSelector, Expr? havingPredicate});
  static Expr having(Expr predicate);
  static Expr join({required Expr outer, required Expr inner, required Expr outerKey, required Expr innerKey, required Expr resultSelector, String joinType = 'INNER'});
}
```

### Concrete node types

| Type | Holds | Built by |
|---|---|---|
| `ConstExpr` | `Object? value` | `Expr.const_(value)` |
| `ParamExpr` | `String name` | `Expr.param('u')` |
| `LambdaExpr` | `List<ParamExpr> params, Expr body` | `Expr.lambda([...], body)` |
| `BinaryExpr` | `String op, Expr left, Expr right` | `Expr.binary('==', left, right)` |
| `UnaryExpr` | `String op, Expr operand` | `Expr.unary('!', operand)` |
| `MemberAccessExpr` | `Expr target, String name` | `Expr.member(target, 'name')` |
| `MethodCallExpr` | `Expr target, String method, List<Expr> args` | `Expr.call(target, 'name', [...])` |
| `NullExpr` | (singleton) | `Expr.null_` |
| `ListExpr` | `List<Expr> items` | `Expr.list([...])` |
| `MapLiteralExpr` | `List<MapEntry<Expr, Expr>>` | `Expr.map([MapEntry(...)...])` |
| `TernaryExpr` | `cond, thenBranch, elseBranch` | `Expr.ternary({...})` |
| `CoalesceExpr` | `left, right` | `Expr.coalesce(left, right)` |
| `NullSafeAccessExpr` | `target, member` | `Expr.nullSafe(target, 'member')` |
| `AggregateExpr` | `function, selector, distinct` | `Expr.aggregate('sum', selector: ...)` |
| `GroupByExpr` | `keySelector, elementSelector, havingPredicate` | `Expr.groupBy({...})` |
| `HavingExpr` | `predicate` | `Expr.having(predicate)` |
| `JoinExpr` | `outer, inner, outerKey, innerKey, resultSelector, joinType` | `Expr.join({...})` |

### Examples

```dart
// (u) => u.age >= 18
Expr.lambda(
  <Expr>[Expr.param('u')],
  Expr.binary('>=',
    Expr.member(Expr.param('u'), 'age'),
    Expr.const_(18)),
);

// (u) => u.name.toUpperCase()
Expr.lambda(
  <Expr>[Expr.param('u')],
  Expr.call(Expr.member(Expr.param('u'), 'name'), 'toUpperCase', <Expr>[]),
);

// (u) => u.discount ?? 0
Expr.lambda(
  <Expr>[Expr.param('u')],
  Expr.coalesce(
    Expr.member(Expr.param('u'), 'discount'),
    Expr.const_(0)),
);

// (u) => u.discount != null ? u.discount : 0
Expr.lambda(
  <Expr>[Expr.param('u')],
  Expr.ternary(
    cond: Expr.binary('!=',
      Expr.member(Expr.param('u'), 'discount'),
      Expr.null_),
    thenBranch: Expr.member(Expr.param('u'), 'discount'),
    elseBranch: Expr.const_(0),
  ),
);

// (u) => u?.address?.city
Expr.lambda(
  <Expr>[Expr.param('u')],
  Expr.nullSafe(
    Expr.nullSafe(Expr.param('u'), 'address'),
    'city'),
);
```

## The visitor pattern

`Expr` is a sealed class. Both providers consume the
tree through the `ExprVisitor<R>` interface:

```dart
abstract class ExprVisitor<R> {
  R visitConst(ConstExpr e);
  R visitParam(ParamExpr e);
  R visitLambda(LambdaExpr e);
  R visitBinary(BinaryExpr e);
  R visitUnary(UnaryExpr e);
  R visitMemberAccess(MemberAccessExpr e);
  R visitMethodCall(MethodCallExpr e);
  R visitNull(NullExpr e);
  R visitList(ListExpr e);
  R visitAggregate(AggregateExpr e);
  R visitGroupBy(GroupByExpr e);
  R visitHaving(HavingExpr e);
  R visitJoin(JoinExpr e);
  R visitMapLiteral(MapLiteralExpr e);
  R visitTernary(TernaryExpr e);
  R visitCoalesce(CoalesceExpr e);
  R visitNullSafeAccess(NullSafeAccessExpr e);
  R visitNavRef(NavRef e);
}
```

The in-memory provider uses `Expr.eval(ctx)` directly
(the tree self-evaluates). The SQL provider writes
a `SqlTranslator` visitor that walks the tree and
emits SQL fragments.

External visitors (for codegen, IDE tooling, custom
backends) extend `ExprVisitor<R>` and call
`expr.accept(this)`.

## Async terminals

There are no `*Async_` variants of the terminals.
`IQueryable<T>` is synchronous by design; the
deferred-execution semantics assume a non-async
chain. If you need async iteration, use
`Stream<T>.fromIterable(queryable)` or `for await`
over the underlying `DbSet<T>` (which is async via
the SQLite layer).

This is by design: the LINQ chain composes
synchronously, and the underlying provider is
responsible for any I/O. The in-memory provider
doesn't need async; the SQLite provider does its
async work in `toList()` / `first_()` / etc. by
flushing the query and materialising the result.

---

## SQL translator subsystem

The SQL translation lives in `lib/src/linq/sql/`
and is **engine-agnostic**. The translator walks
an `Expr` tree and emits a SQL fragment; the
dialect controls the engine-specific bits
(placeholder format, substring search, JSON-object
construction). SQLite is the authoritative SQL
push-down engine for the current line. Postgres and
Web expose engine-specific providers and raw/async
database operations, but the framework does not claim
cross-engine LINQ push-down parity.

### `SqlDialect`

The engine-specific surface of the SQL layer. A
single class with three overridable methods; the
default implementation is SQLite-flavoured:

```dart
class SqlDialect {
  const SqlDialect();
  String placeholder() => '?';
  String stringContainsFunction() => 'INSTR';
  String jsonObjectFunction() => 'json_object';
}

class DefaultDialect extends SqlDialect {
  const DefaultDialect();
}
```

| Method | Default | SQLite | Postgres | MySQL |
|---|---|---|---|---|
| `placeholder()` | `'?'` | `?` | rewritten to `$1, $2, …` by the provider | `?` |
| `stringContainsFunction()` | `'INSTR'` | `INSTR` | `STRPOS` | `LOCATE` |
| `jsonObjectFunction()` | `'json_object'` | `json_object` (3.38+) | `jsonb_build_object` | `JSON_OBJECT` |

Engines that diverge pass a `const` subclass of
`SqlDialect` that overrides the methods they
need. The `DefaultDialect` is a `const` alias for
`SqlDialect` — they behave identically. The 2.0.0
dialect abstraction captures only the differences
that the SQLite and Postgres engines actually need
today; future engines (MySQL, MSSQL) may add more
methods, each with a default implementation that
maps to the standard SQL behaviour.

### `SqlFragment`

The output of the translator: a piece of SQL plus
the bind parameters that go with it.

```dart
class SqlFragment {
  final String sql;
  final List<Object?> binds;
  const SqlFragment(this.sql, [List<Object?>? binds]);
  SqlFragment combine(SqlFragment other);
  SqlFragment parens();
  SqlFragment withPrefix(String prefix);
}
```

| Member | Purpose |
|---|---|
| `sql` | The SQL text. May contain `?` placeholders that are bound by `binds` in order. |
| `binds` | The values to bind to the `?` placeholders, in order. |
| `combine(other)` | Side-by-side composition: `(this.sql) (other.sql)` with the bind lists concatenated. Used to assemble `WHERE a AND b` from two fragments. |
| `parens()` | Wraps the fragment in parentheses without re-binding. |
| `withPrefix(prefix)` | Prefixes the SQL (e.g. `'WHERE '`); appends a single space if the prefix doesn't already end in one. |

The `ExprVisitor<SqlFragment>` implementation
(`SqlTranslator`) returns a `SqlFragment` from each
visit method; the caller combines the fragments
to form the final `SELECT … FROM … WHERE …` text.

### `SqlTranslator`

Walks an `Expr` tree and produces a
`SqlFragment`. Stateless — the visitor can be
reused across translations.

```dart
class SqlTranslator implements ExprVisitor<SqlFragment> {
  SqlTranslator({this.tableAlias = 'u', this.dialect = const DefaultDialect()});

  String tableAlias;
  SqlDialect dialect;

  SqlFragment translate(Expr e);
  SqlFragment translateLambda(Expr lambda);
}
```

| Member | Purpose |
|---|---|
| `tableAlias` | The SQL alias for the table whose columns the lambda's body refers to. Default `'u'`. Must match the lambda's parameter name. |
| `dialect` | The `SqlDialect` that controls placeholder / function names. Default `DefaultDialect()` (SQLite-flavoured). |
| `translate(e)` | Convenience for `e.accept(this)`. |
| `translateLambda(lambda)` | Translates a top-level `LambdaExpr` (the body of a `where_` clause) and returns a fragment suitable for use after a SQL `WHERE` keyword. Validates that the argument is a `LambdaExpr` with one parameter whose name matches `tableAlias`. |

The translator implements every `visit*` method of
`ExprVisitor<SqlFragment>`. A summary of what each
node maps to:

| Expr node | SQL output |
|---|---|
| `ConstExpr(value)` | `?` with `value` as the bind (or literal `NULL` for `null`) |
| `ParamExpr('u')` | the table alias `u` |
| `BinaryExpr(op, l, r)` | `(l <mapped-op> r)` with concatenated binds |
| `UnaryExpr(op, x)` | `NOT (x)` for `!`, `-(x)` for unary `-` |
| `MemberAccessExpr(ParamExpr('u'), name)` | the column name (no quoting — see comment in source) |
| `MemberAccessExpr(NavRef, name)` | `<alias>.<name>` and registers the JOIN |
| `MethodCallExpr` | `startsWith`/`endsWith` → `substr`; `contains` → dialect's `INSTR`/`STRPOS`; `length` → `LENGTH`; `toUpperCase`/`toLowerCase`/`trim` → `UPPER`/`LOWER`/`TRIM`; `isEmpty`/`isNotEmpty` → `(col = '')` / `(col <> '')` |
| `NullExpr` | `NULL` |
| `ListExpr([a, b, c])` | `(<a>, <b>, <c>)` (the SQL IN-list form) |
| `MapLiteralExpr` | `dialect.jsonObjectFunction()(key, value, …)` |
| `TernaryExpr` | `CASE WHEN <cond> THEN <then> ELSE <else> END` |
| `CoalesceExpr` | `COALESCE(<l>, <r>)` |
| `NullSafeAccessExpr` | `CASE WHEN <target> IS NULL THEN NULL ELSE <target>.<member> END` |
| `AggregateExpr` | `<FN>([DISTINCT ] <selector>)`; `COUNT(*)` when the selector is `NullExpr` |
| `GroupByExpr` | `GROUP BY <key>[, <element>]` (the caller splices it into the outer SELECT) |
| `HavingExpr` | `HAVING <predicate>` |
| `JoinExpr` | `[<type>] JOIN <inner> ON <outerKey> = <innerKey>` (the caller splices it) |
| `NavRef` | `<alias>.<pkColumn>` and registers an `INNER JOIN` on the navigation |

Binary operator mapping (`==` → `=`, `!=` → `<>`,
`&&` → `AND`, `||` → `OR`, etc.) is in the static
`_mapBinaryOp` table inside the translator. The
`Placeholder` rule is unified: the translator
always emits `?`; the provider rewrites to the
engine-specific form (Postgres does the rewrite;
SQLite leaves them as-is).

Example:

```dart
final translator = SqlTranslator(tableAlias: 'u');
final frag = translator.translateLambda(
  Expr.lambda(
    [Expr.param('u')],
    Expr.binary('&&',
      Expr.binary('>=', Expr.member(Expr.param('u'), 'age'), Expr.const_(18)),
      Expr.call(Expr.member(Expr.param('u'), 'name'), 'startsWith', [Expr.const_('A')]),
    ),
  ),
);
// frag.sql   == "(age >= ?) AND (substr(name, 1, ?) = ?)"
// frag.binds == [18, 1, 'A']
```

### `LegacySyncQueryProvider`

The marker interface that an engine implements to
expose the 1.x-style **synchronous** LINQ API.

```dart
abstract class LegacySyncQueryProvider {
  List<Map<String, Object?>> selectWithBinds(String sql, List<Object?> binds);
}
```

`selectWithBinds` runs a `SELECT` and returns the
rows synchronously — no `Future` wrapping. The
underlying binding is what makes this possible:

- `d_rocket_engine_sqlite`: `SqliteQueryProvider
  implements LegacySyncQueryProvider` (the
  `package:sqlite3` binding is sync).
- `d_rocket_engine_postgres`: `PostgresQueryProvider`
  does **not** implement it (the `package:postgres`
  binding is async-only).
- `d_rocket_engine_web`: the IndexedDB binding is
  async-only, so it will **not** implement it either.

The `Queryable` checks at runtime: when its
provider is a `LegacySyncQueryProvider`, the sync
methods (`toList_`, `count_`, `first_`, `sum_`,
`min_`, `max_`) work; otherwise they throw a clear
"this engine is async-only; use the `*Async_`
methods" error.

### Legacy sync / async split

The current LINQ surface is split into
three tiers, in order of preference:

1. **Async terminals** (`toListAsync_`,
   `countAsync_`, `firstAsync_`, `anyAsync_`,
   `allAsync_`, etc.) — engine-agnostic. These are
   the preferred engine-agnostic path.
2. **Sync terminals** (`toList_`, `count_`,
   `first_`, etc.) — only available when the
   provider is a `LegacySyncQueryProvider`. Engines
   that have a synchronous binding expose them;
   async-only engines throw.
3. **Sync iteration** (the `IQueryable<T>.iterator`
   path used by `for ... in`) — also goes through
   the legacy sync provider when the source is a
   `Queryable<T>`. The in-memory provider
   (`EnumerableQuery`) is always sync.

The split is intentionally explicit. The same
code that calls `first_` on a `Queryable` backed
by SQLite works unchanged, and a Postgres-backed
call site fails with a clear runtime error rather
than silently dropping data.

The sync API remains supported for synchronous engines
such as SQLite and for in-memory queries. Use the async
variants when the selected engine is async-only or when
the application wants one engine-agnostic terminal style.

---

## Logging helpers

### `redactPragmaKey`

Top-level function. Replaces the literal value of
a `PRAGMA key = '...'` or `PRAGMA rekey = '...'`
statement with `'***'`, so the password never
appears in logs, crash reports, or any other
observer:

```dart
String redactPragmaKey(String sql);
```

```dart
redactPragmaKey("PRAGMA key = 'hunter2'");
// → "PRAGMA key = '***'"

redactPragmaKey("PRAGMA rekey = 'O''Brien'");
// → "PRAGMA rekey = '***'"

redactPragmaKey("SELECT * FROM users");
// → "SELECT * FROM users"   (unmodified)
```

The function is **case-insensitive** and tolerant
of whitespace variations; it only matches the
single-quoted form (which is what d_rocket itself
emits when applying the key).

The function does **not** try to detect keys that
are passed via a `?` placeholder — `PRAGMA` does
not accept bound parameters in SQLite, so a
`PRAGMA key = ?` form is a no-op in the engine
and has no key value to redact.

`PRAGMA key` / `PRAGMA rekey` are SQLCipher
statements (the form that ships in
`d_rocket_engine_sqlite`). The function is
engine-agnostic and lives in d_rocket core so that
the `LoggingInterceptor` in d_rocket's REST layer
can use it without depending on a specific engine
package.

`LoggingInterceptor` defaults its `redactBody`
parameter to `redactPragmaKey`:

```dart
dRest.use(LoggingInterceptor());
// equivalent to:
dRest.use(LoggingInterceptor(redactBody: redactPragmaKey));
```

Pass a custom `redactBody` to extend or replace
the default redaction (e.g. add a regex for
`Authorization: Bearer …` headers, or strip
custom keys entirely):

```dart
dRest.use(LoggingInterceptor(
  redactBody: (sql) => redactPragmaKey(sql).replaceAll(
    RegExp(r"Bearer\s+[A-Za-z0-9._\-]+"),
    'Bearer ***',
  ),
));
```

## API reference

### `IQueryable<T>`

Abstract queryable interface. Extends `Iterable<T>`.
Two getters: `provider`, `expression`.

### `IQueryProvider`

Abstract backend. Methods: `createQuery<T>(Expr)`,
`execute<TResult>(Expr)`.

In-memory expression evaluation binds every declared lambda parameter from
the supplied context. This supports two-sided joins and accumulator
expressions without changing the provider contract.

`EnumerableQueryProvider.instance` evaluates scalar expressions. When a
provider must create a query from a source-bound single-parameter predicate,
use `EnumerableQueryProvider.from(<Object?>[...])`; its result remains a lazy
`IQueryable<T>`. The normal `asQueryable()` extension is still the preferred
entry point for fluent in-memory pipelines.

`Expr.nullSafe(...)` uses the same `RecordLike`/map member dispatcher as
`Expr.member(...)`. A nullable nested model therefore returns `null` without
throwing, while a present nested model can be traversed in memory.

### `Expr` and the 18 concrete node types

See [The Expr DSL](#the-expr-dsl) above.

### `ExprVisitor<R>`

External visitor. One `visit*` method per node type.

### `IGrouping<TKey, T>`

Result of `groupBy_`. Extends `Iterable<T>`, has
`key` and `length` fields.

### `ILookup<TKey, TElement>`

Result of `toLookup_`. Extends
`Iterable<IGrouping<TKey, TElement>>`, has
`containsKey`, `operator []`, `keys`, `length`.

### `asQueryable()` extension

Lifts an `Iterable<T>` to `IQueryable<T>`. The
conversion is cheap — no elements are iterated
until a terminal runs.

### The 40+ operators

See [The 40+ operators](#the-40-operators) above.
All operators are extension methods on
`IQueryable<T>`, in one file per category under
`lib/src/linq/operators/`.
