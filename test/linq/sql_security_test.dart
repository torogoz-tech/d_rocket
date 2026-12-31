import 'package:d_rocket/d_rocket.dart';
import 'package:test/test.dart';

void main() {
  group('SQL identifier security', () {
    test('accepts generated identifiers', () {
      expect(SqlIdentifier.validate('customer_id'), 'customer_id');
      expect(SqlIdentifier.validate('_private'), '_private');
    });

    test('rejects quotes and comments in identifiers', () {
      expect(
        () => SqlIdentifier.validate('name" OR 1=1 --'),
        throwsArgumentError,
      );
      expect(
        () => SqlIdentifier.validate('name/*comment*/'),
        throwsArgumentError,
      );
    });

    test('rejects multi-statement identifier payloads', () {
      expect(
        () => SqlIdentifier.validate('name; DROP TABLE users'),
        throwsArgumentError,
      );
    });

    test('translator keeps values parameterized', () {
      final SqlFragment fragment = Expr.binary(
        '==',
        Expr.member(Expr.param('u'), 'name'),
        Expr.const_("' OR 1=1 --"),
      ).accept(SqlTranslator());

      expect(fragment.sql, '(name = ?)');
      expect(fragment.binds, ["' OR 1=1 --"]);
      expect(fragment.sql, isNot(contains("' OR 1=1")));
    });

    test('translator rejects an injected member name', () {
      expect(
        () => Expr.member(
          Expr.param('u'),
          'name" OR 1=1 --',
        ).accept(SqlTranslator()),
        throwsArgumentError,
      );
    });

    test('queryable rejects an injected table name before execution', () {
      expect(
        () => Queryable<Object>(
          table: 'users; DROP TABLE audit',
          reader: (Map<String, Object?> row) => row,
        ),
        throwsArgumentError,
      );
    });
  });
}
