import 'package:d_rocket/d_rocket.dart';

part 'consumer_event.d_rocket_serializer.g.dart';

@Serializable()
class ConsumerEventEvent {
  const ConsumerEventEvent({required this.message});

  final String message;
}
