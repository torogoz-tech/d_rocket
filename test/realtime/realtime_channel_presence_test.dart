import 'package:d_rocket/d_rocket.dart';
import 'package:test/test.dart';

void main() {
  test('typed channel delivers metadata and removes pending message on ack',
      () async {
    final RealtimeChannel<String> channel = RealtimeChannel<String>(
      name: 'orders',
    );
    final Future<RealtimeChannelMessage<String>> next = channel.messages.first;
    final RealtimeChannelMessage<String> delivered = await channel.deliver(
      'created',
      id: 'event-1',
      metadata: <String, Object?>{'source': 'sse'},
    );

    expect((await next).payload, 'created');
    expect(delivered.metadata['source'], 'sse');
    expect(channel.pendingCount, 1);
    await delivered.ack();
    await delivered.ack();
    expect(channel.pendingCount, 0);
    await channel.close();
  });

  test('channel authorization is evaluated per operation', () async {
    final List<String> operations = <String>[];
    final RealtimeChannel<int> channel = RealtimeChannel<int>(
      name: 'private',
      authorize: (String operation) {
        operations.add(operation);
        return operation == 'deliver';
      },
    );

    await expectLater(
      channel.publish(1, id: 'outgoing'),
      throwsStateError,
    );
    await channel.deliver(2, id: 'incoming');
    expect(operations, <String>['publish', 'deliver']);
    await channel.close();
  });

  test('channel rejects duplicate IDs and applies its pending capacity',
      () async {
    final RealtimeChannel<String> channel = RealtimeChannel<String>(
      name: 'bounded',
      capacity: 1,
    );

    await channel.deliver('first', id: 'same-id');
    await expectLater(
      channel.deliver('duplicate', id: 'same-id'),
      throwsArgumentError,
    );
    await expectLater(
      channel.deliver('second', id: 'second-id'),
      throwsStateError,
    );
    await channel.close();
  });

  test('presence tracker emits immutable room snapshots', () async {
    final RealtimePresenceTracker tracker = RealtimePresenceTracker(
      room: 'team',
    );
    final Future<RealtimePresenceSnapshot> next = tracker.snapshots.first;
    final RealtimePresenceSnapshot joined = tracker.upsert(
      'user-1',
      metadata: <String, Object?>{'role': 'admin'},
    );

    expect((await next).members.single.metadata['role'], 'admin');
    expect(joined.members.single.id, 'user-1');
    expect(tracker.snapshot.members, hasLength(1));
    expect(tracker.leave('user-1').members, isEmpty);
    await tracker.close();
    expect(() => tracker.upsert('user-2'), throwsStateError);
  });
}
