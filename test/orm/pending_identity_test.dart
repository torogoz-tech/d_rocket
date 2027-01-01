import 'package:d_rocket/d_rocket.dart';
import 'package:test/test.dart';

void main() {
  test('distinct instances with one identity hash retain independent states',
      () {
    final tracker = ChangeTracker();
    addTearDown(tracker.dispose);
    final seen = <int, Object>{};
    for (var i = 0; i < 500000; i++) {
      final second = Object();
      final hash = identityHashCode(second);
      final first = seen[hash];
      if (first == null) {
        seen[hash] = second;
        continue;
      }
      expect(identical(first, second), isFalse);
      tracker.track(first, EntityState.added);
      tracker.track(second, EntityState.added);
      tracker.track(second, EntityState.modified);
      expect(tracker.length, 2);
      expect(tracker.entries.first.entity, same(first));
      expect(tracker.entries.last.entity, same(second));
      expect(tracker.entries.last.state, EntityState.modified);
      tracker.rekey('<pending:$hash>', 42);
      expect(tracker[42]!.entity, same(first));
      tracker.track(first, EntityState.modified);
      expect(tracker.length, 2);
      expect(tracker[42]!.state, EntityState.modified);
      expect(tracker.untrackEntity(second), isTrue);
      expect(tracker.untrack(42), isTrue);
      expect(tracker.length, 0);
      tracker.track(first, EntityState.added);
      tracker.clear();
      tracker.track(second, EntityState.added);
      expect(tracker['<pending:$hash>']!.entity, same(second));
      return;
    }
    fail('No equal identity hashes in this runtime sample');
  });
}
