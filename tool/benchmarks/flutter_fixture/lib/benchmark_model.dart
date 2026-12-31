import 'package:d_rocket/d_rocket.dart';

part 'benchmark_model.d_rocket_form.g.dart';
part 'benchmark_model.d_rocket_orm.g.dart';
part 'benchmark_model.d_rocket_serializer.g.dart';

@Serializable(copyWith: true, equality: true)
@Form()
@Table(name: 'benchmark_items')
class BenchmarkModel {
  BenchmarkModel({
    required this.id,
    required this.name,
    required this.timestamp,
  });

  @PrimaryKey()
  @Column()
  final String id;

  @Column()
  @Required()
  final String name;

  @Column()
  final DateTime timestamp;
}
