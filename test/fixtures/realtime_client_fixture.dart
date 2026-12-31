import 'package:d_rocket/d_rocket.dart';

import 'realtime_chat_event.dart';
import 'realtime_message_event.dart' as models;

part 'realtime_client_fixture.d_rocket_realtime.g.dart';

@WebSocketClient(
  url: 'wss://example.test/events',
  sendEventNames: <String>['chat'],
  receiveEventNames: <String>['message'],
)
abstract class RealtimeClientFixture {}
