import 'package:d_rocket/d_rocket.dart';

part 'authors.d_rocket_orm.g.dart';

@Table()
class Authors {
  Authors({required this.id});

  @PrimaryKey()
  final int id;
}
