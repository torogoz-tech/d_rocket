import 'package:d_rocket/d_rocket.dart';

import 'field_row.dart';

part 'field_page.d_rocket_serializer.g.dart';

@Serializable()
class FieldPage {
  const FieldPage({required this.rows});
  final List<FieldRow> rows;
}
