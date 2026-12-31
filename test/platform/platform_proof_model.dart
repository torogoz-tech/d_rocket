import 'package:d_rocket/d_rocket.dart';

import 'platform_proof_status.dart';

part 'platform_proof_model.d_rocket_form.g.dart';
part 'platform_proof_model.d_rocket_orm.g.dart';
part 'platform_proof_model.d_rocket_serializer.g.dart';

@Serializable()
@Form()
@Table(name: 'platform_proof_items')
class PlatformProofModel {
  PlatformProofModel({
    required this.id,
    required this.name,
    required this.status,
    required this.timestamp,
    required this.amount,
  });

  @PrimaryKey()
  @Column()
  final String id;

  @Column()
  @Required()
  final String name;

  @Column()
  final PlatformProofStatus status;

  @Column()
  final DateTime timestamp;

  @Column()
  final double amount;
}
