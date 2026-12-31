import 'package:d_rocket/d_rocket.dart';

part 'consumer_form.d_rocket_form.g.dart';
part 'consumer_form.d_rocket_serializer.g.dart';

@Serializable()
@Form()
class ConsumerLogin {
  const ConsumerLogin({required this.email, required this.password});

  @Required()
  final String email;

  @Required()
  final String password;
}
