import 'package:d_rocket/d_rocket.dart';

part 'realtime_message_event.d_rocket_serializer.g.dart';

@Serializable()
class MessageEvent {
  const MessageEvent({required this.text});

  final String text;
}
