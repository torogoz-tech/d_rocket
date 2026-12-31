import 'package:d_rocket/d_rocket.dart';

import 'authors.dart';

part 'foreign_key_codegen.d_rocket_orm.g.dart';

@Table()
class ForeignKeyCodegenEntity {
  ForeignKeyCodegenEntity({required this.id, required this.authorId});

  @PrimaryKey()
  final int id;

  @ForeignKey(
    table: 'authors',
    column: 'id',
    onDelete: OnDeleteAction.cascade,
  )
  final int authorId;
}
