import 'package:d_rocket/d_rocket.dart';
import 'package:test/test.dart';

void main() {
  test('integer decoding preserves integral numbers and rejects data loss', () {
    expect(Serializer.decodeInt(105), 105);
    expect(Serializer.decodeInt(-105.0), -105);
    for (final value in [
      105.9,
      -0.2,
      double.infinity,
      double.nan,
      '105',
      null
    ]) {
      expect(() => Serializer.decodeInt(value), throwsFormatException);
    }
  });
}
