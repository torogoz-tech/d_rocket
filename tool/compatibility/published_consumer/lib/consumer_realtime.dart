import 'package:d_rocket/d_rocket.dart';

import 'consumer_event.dart';

part 'consumer_realtime.d_rocket_realtime.g.dart';

@SseClient(
  url: 'https://example.invalid/events',
  receiveEventNames: <String>['consumerEvent'],
)
abstract class ConsumerEvents {}
