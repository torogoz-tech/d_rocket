import 'package:d_rocket/d_rocket.dart';

part 'realtime_chat_event.d_rocket_serializer.g.dart';

@Serializable()
class ChatEvent {
  const ChatEvent({required this.text});

  final String text;
}
