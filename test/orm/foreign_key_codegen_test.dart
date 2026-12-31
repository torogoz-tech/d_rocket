import 'package:d_rocket/d_rocket.dart';
import 'package:test/test.dart';

import '../fixtures/foreign_key_codegen.dart';

void main() {
  test('builder preserves @ForeignKey(onDelete) in generated metadata', () {
    registerForeignKeyCodegenEntityEntityMeta();

    final EntityMeta meta = EntityRegistry.metaFor(
      ForeignKeyCodegenEntity,
    );
    final ColumnMeta authorId = meta.columns.firstWhere(
      (ColumnMeta column) => column.dartField == 'authorId',
    );

    expect(authorId.foreignTable, 'authors');
    expect(authorId.foreignColumn, 'id');
    expect(authorId.onDelete, OnDeleteAction.cascade);
    expect(meta.createTableDdl(), contains('ON DELETE CASCADE'));
  });
}
