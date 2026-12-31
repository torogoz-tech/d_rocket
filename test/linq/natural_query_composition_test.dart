import 'package:d_rocket/d_rocket.dart';
import 'package:test/test.dart';

void main() {
  final users = <Map<String, Object?>>[
    {'name': 'Ana', 'age': 25, 'active': true},
    {'name': 'Bob', 'age': 17, 'active': true},
    {'name': 'Cara', 'age': 30, 'active': false},
  ].asQueryable();

  test('natural where and_ composition works in memory', () {
    final result = users
        .where_((Map<String, Object?> user) => user['active'] == true)
        .and_((Map<String, Object?> user) => user['age']! as int >= 18)
        .toList();

    expect(result.map((user) => user['name']), ['Ana']);
  });

  test('natural or_ composition works in memory', () {
    final result = users
        .where_((Map<String, Object?> user) => user['name'] == 'Ana')
        .or_((Map<String, Object?> user) => user['name'] == 'Cara')
        .toList();

    expect(result.map((user) => user['name']), ['Ana', 'Cara']);
  });

  test('Expr predicates compose into one SQL fragment', () {
    final SqlTranslator translator = SqlTranslator();
    final Queryable<Map<String, Object?>> query =
        Queryable<Map<String, Object?>>(
      table: 'users',
      reader: (Map<String, Object?> row) => row,
    );
    final Queryable<Map<String, Object?>> composed = query
        .where_(Expr.lambda(
          <Expr>[Expr.param('u')],
          Expr.binary(
            '==',
            Expr.member(Expr.param('u'), 'active'),
            Expr.const_(true),
          ),
        ))
        .and_(Expr.lambda(
          <Expr>[Expr.param('u')],
          Expr.binary(
            '>=',
            Expr.member(Expr.param('u'), 'age'),
            Expr.const_(18),
          ),
        ));

    final SqlFragment fragment = translator.translateLambda(
      composed.expression! as LambdaExpr,
    );
    expect(fragment.sql, '((active = ?) AND (age >= ?))');
    expect(fragment.binds, [true, 18]);
  });

  test('natural selectors cover projection, ordering and aggregation', () {
    final List<String> names = users
        .where_((Map<String, Object?> user) => user['active'] == true)
        .orderByDescending_((Map<String, Object?> user) => user['age']! as int)
        .select_<String>((Map<String, Object?> user) => user['name']! as String)
        .toList();

    expect(names, ['Ana', 'Bob']);
    expect(
      users.sum_((Map<String, Object?> user) => user['age']! as int),
      72,
    );
    expect(
      users.aggregate_<int>(
        seed: 0,
        func: (int total, Map<String, Object?> user) =>
            total + (user['age']! as int),
      ),
      72,
    );
  });

  test('natural lookup accepts a typed key selector', () {
    final ILookup<bool, Map<String, Object?>> lookup = users.toLookup_<bool>(
      keySelector: (Map<String, Object?> user) => user['active']! as bool,
    );

    expect(lookup[true].map((user) => user['name']), ['Ana', 'Bob']);
    expect(lookup[false].single['name'], 'Cara');
  });

  test('natural quantifiers accept typed predicates', () {
    expect(
      users.all_((Map<String, Object?> user) => user.containsKey('name')),
      isTrue,
    );
    expect(
      users.any_(where: (Map<String, Object?> user) => user['age'] == 30),
      isTrue,
    );
  });
}
