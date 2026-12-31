import 'dart:async';

import 'package:d_rocket/d_rocket.dart';
import 'package:test/test.dart';

import '../realtime/fake_sse_connection.dart';

void main() {
  test('auto migration keeps the parent table for underscored indexes', () {
    const SchemaSnapshot oldSnapshot = SchemaSnapshot(
      version: 1,
      tables: <SchemaTable>[
        SchemaTable(
          name: 'patient_admissions',
          columns: <SchemaColumn>[],
          indexes: <SchemaIndex>[],
          primaryKey: <String>[],
        ),
      ],
    );
    const SchemaSnapshot newSnapshot = SchemaSnapshot(
      version: 1,
      tables: <SchemaTable>[
        SchemaTable(
          name: 'patient_admissions',
          columns: <SchemaColumn>[],
          indexes: <SchemaIndex>[
            SchemaIndex(
              name: 'patient_admissions_ward_idx',
              columns: <String>['ward'],
            ),
          ],
          primaryKey: <String>[],
        ),
      ],
    );

    final List<SchemaDiff> diff = computeSchemaDiff(oldSnapshot, newSnapshot);
    expect(diff.single.sql, contains('ON patient_admissions (ward)'));
    expect(diff.single.sql, isNot(contains('ON patient (ward)')));
  });

  test('invalid calendar dates are rejected instead of normalized', () {
    expect(
      () => Serializer.parseDate('2026-02-31', 'yyyy-MM-dd'),
      throwsFormatException,
    );
  });

  test('DateTime JSON is normalized to UTC', () {
    final DateTime local = DateTime.parse('2026-11-21T12:34:56-06:00');
    expect(
      Serializer.encodeDynamic(local),
      '2026-11-21T18:34:56.000Z',
    );
    expect(
      Serializer.formatDate(local, 'iso8601'),
      '2026-11-21T18:34:56.000Z',
    );
  });

  test('enum map keys use their JSON wire names', () {
    final Object? encoded = Serializer.encodeDynamic(<_Ward, int>{
      _Ward.icu: 2,
    });
    expect((encoded! as Map<Object?, Object?>).keys.single, 'icu');
  });

  test('async form validation stays validating until validators finish',
      () async {
    final Completer<FormError?> gate = Completer<FormError?>();
    final FormFieldState<String> field = FormFieldState<String>(
      initialValue: '123',
      asyncValidators: <AsyncFormValidator<String>>[
        (String? _) => gate.future,
      ],
    );

    final Future<bool> validation = field.validateAsync();
    await Future<void>.delayed(Duration.zero);
    expect(field.validationState, FormValidationState.validating);
    gate.complete(null);
    expect(await validation, isTrue);
    await field.dispose();
  });

  test('SSE can restart after exhausting its retry budget', () async {
    int created = 0;
    final SseReconnector reconnector = SseReconnector(
      url: Uri.parse('https://example.test/events'),
      factory: () {
        created++;
        return FakeSseConnection()..statusCode = 503;
      },
      initialBackoff: Duration.zero,
      maxAttempts: 1,
    );
    final StreamSubscription<SseEvent> subscription =
        reconnector.events.listen((_) {}, onError: (_, __) {});

    await reconnector.start();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    final int before = created;
    await reconnector.start();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(created, greaterThan(before));
    await subscription.cancel();
    await reconnector.dispose();
  });

  test('SSE optionally buffers events until the first listener', () async {
    final FakeSseConnection connection = FakeSseConnection();
    final SseReconnector reconnector = SseReconnector(
      url: Uri.parse('https://example.test/events'),
      factory: () => connection,
      bufferUntilListened: true,
    );
    await reconnector.start();
    connection.emit(const SseEvent(data: 'buffered'));
    await Future<void>.delayed(Duration.zero);

    final List<SseEvent> events = <SseEvent>[];
    final StreamSubscription<SseEvent> subscription =
        reconnector.events.listen(events.add);
    await Future<void>.delayed(Duration.zero);
    expect(events.single.data, 'buffered');
    await subscription.cancel();
    await reconnector.dispose();
  });
}

enum _Ward { icu }
