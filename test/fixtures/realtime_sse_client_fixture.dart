import 'package:d_rocket/d_rocket.dart';

import 'realtime_message_event.dart' as models;

part 'realtime_sse_client_fixture.d_rocket_realtime.g.dart';

@SseClient(
  url: 'https://example.test/events',
  receiveEventNames: <String>['message'],
)
abstract class RealtimeSseClientFixture {}
