import 'column.dart';
import 'on_delete_action.dart';

/// Marks a field as a foreign key referencing
/// another `@Table`.
///
/// Convenience wrapper around [Column] with
/// `isForeignKey: true` and a target table/column
/// reference. The optional [onDelete] policy is carried
/// into [ColumnMeta] and emitted in the table DDL.
class ForeignKey extends Column {
  /// The target table (e.g. `'authors'`). Must be
  /// the snake_case table name, not the Dart class
  /// name.
  final String table;

  /// The target column in the referenced table
  /// (e.g. `'id'`).
  final String column;

  /// Action SQLite applies when the referenced row is deleted.
  final OnDeleteAction onDelete;

  const ForeignKey({
    super.name,
    super.nullable,
    super.defaultValue,
    required this.table,
    required this.column,
    this.onDelete = OnDeleteAction.noAction,
  }) : super(isForeignKey: true);
}
