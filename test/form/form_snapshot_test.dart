import 'package:d_rocket/d_rocket.dart';
import 'package:test/test.dart';

void main() {
  test('form snapshots round-trip raw values and interaction state', () {
    final FormFieldState<int> age = FormFieldState<int>(
      parser: FormValueParser<int>(
        parse: (Object? value) => int.parse(value.toString()),
      ),
    );
    final FormState<Map<String, Object?>> form =
        FormState<Map<String, Object?>>(
      fields: <String, FormFieldState<Object?>>{'age': age},
      builder: () => <String, Object?>{'age': age.value},
    );

    age.setRawValue('42');
    age.disable();
    final Map<String, Object?> encoded = form.snapshot().toJson();
    final FormStateSnapshot restored = FormStateSnapshot.fromJson(encoded);

    final FormFieldState<int> freshAge = FormFieldState<int>(
      parser: FormValueParser<int>(
        parse: (Object? value) => int.parse(value.toString()),
      ),
    );
    final FormState<Map<String, Object?>> fresh =
        FormState<Map<String, Object?>>(
      fields: <String, FormFieldState<Object?>>{'age': freshAge},
      builder: () => <String, Object?>{'age': freshAge.value},
    );
    fresh.restoreSnapshot(restored);

    expect(freshAge.rawValue, '42');
    expect(freshAge.value, 42);
    expect(freshAge.isTouched, isTrue);
    expect(freshAge.isEnabled, isFalse);
    freshAge.dispose();
    age.dispose();
    form.dispose();
    fresh.dispose();
  });

  test(
      'restoring a compatible snapshot resets missing fields and ignores extras',
      () {
    final FormFieldState<String> name = FormFieldState<String>();
    final FormState<String> form = FormState<String>(
      fields: <String, FormFieldState<Object?>>{'name': name},
      builder: () => name.value ?? '',
    );
    name.setValue('current');

    form.restoreSnapshot(
      const FormStateSnapshot(
        fields: <String, FormFieldSnapshot>{
          'removedLater': FormFieldSnapshot(
            rawValue: 'ignored',
            isTouched: true,
            isEnabled: true,
          ),
        },
      ),
    );

    expect(name.value, isNull);
    expect(name.isTouched, isFalse);
    name.dispose();
    form.dispose();
  });
}
