import 'package:d_rocket/d_rocket.dart';

part 'field_row.d_rocket_serializer.g.dart';
part 'field_row.d_rocket_orm.g.dart';

@Serializable()
@Table(name: 'FieldRows')
class FieldRow {
  const FieldRow({required this.id, required this.active, this.optional});

  @PrimaryKey(autoIncrement: false)
  final String id;

  @Column()
  final bool active;

  @Column()
  final bool? optional;
}
