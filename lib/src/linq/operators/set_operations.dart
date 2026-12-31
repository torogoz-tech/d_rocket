/// The set-operation LINQ operators.
///
/// * `union_(other)` — elements in either queryable (no duplicates).
/// * `intersect_(other)` — elements present in both queryables.
/// * `except_(other)` — elements in the first queryable but not the second.
///
/// All three use Dart's `==` (and `hashCode`) for equality.
///
/// In (SQLite) these translate to `UNION`, `INTERSECT`,
/// and `EXCEPT` respectively.
library;

import '../enumerable_query.dart';
import '../i_queryable.dart';

extension SetOps<T> on IQueryable<T> {
  /// Returns the set union of this queryable and [other].
  ///
  /// Duplicates are removed; the result preserves the first-occurrence
  /// order of the first queryable, then the first-occurrence order of the
  /// other queryable.
  ///
  /// Example:
  ///
  /// ```dart
  /// final a = [1, 2, 3].asQueryable;
  /// final b = [3, 4, 5].asQueryable;
  /// final result = a.union_(b).toList;
  /// // → [1, 2, 3, 4, 5]
  /// ```
  IQueryable<T> union_(IQueryable<T> other) {
    final seen = <T>{};
    final out = <T>[];
    for (final e in this) {
      if (seen.add(e)) out.add(e);
    }
    for (final e in other) {
      if (seen.add(e)) out.add(e);
    }
    return EnumerableQuery<T>(out);
  }

  /// Returns the set intersection of this queryable and the other queryable.
  ///
  /// The result preserves the first-occurrence order of the first queryable.
  ///
  /// Example:
  ///
  /// ```dart
  /// final a = [1, 2, 3, 4].asQueryable;
  /// final b = [3, 4, 5, 6].asQueryable;
  /// final result = a.intersect_(b).toList;
  /// // → [3, 4]
  /// ```
  IQueryable<T> intersect_(IQueryable<T> other) {
    final others = other.toSet();
    final seen = <T>{};
    final out = <T>[];
    for (final e in this) {
      if (others.contains(e) && seen.add(e)) out.add(e);
    }
    return EnumerableQuery<T>(out);
  }

  /// Returns the set difference: elements in this queryable that are
  /// not in the other queryable.
  ///
  /// Preserves the order of the first queryable and deduplicates the result.
  ///
  /// Example:
  ///
  /// ```dart
  /// final a = [1, 2, 3, 4].asQueryable;
  /// final b = [3, 4].asQueryable;
  /// final result = a.except_(b).toList;
  /// // → [1, 2]
  /// ```
  IQueryable<T> except_(IQueryable<T> other) {
    final excluded = other.toSet();
    final seen = <T>{};
    final out = <T>[];
    for (final e in this) {
      if (!excluded.contains(e) && seen.add(e)) out.add(e);
    }
    return EnumerableQuery<T>(out);
  }
}
