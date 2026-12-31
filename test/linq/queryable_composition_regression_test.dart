import 'package:d_rocket_engine_sqlite/d_rocket_engine_sqlite.dart';
import 'package:test/test.dart';

void main() {
  late SqliteQueryProvider provider;

  setUp(() {
    provider = SqliteQueryProvider.inMemory();
    provider.execute('CREATE TABLE users (id INTEGER, name TEXT, age INTEGER)');
    provider.execute(
      "INSERT INTO users (id, name, age) VALUES (1, 'Ana', 25)",
    );
    provider.execute(
      "INSERT INTO users (id, name, age) VALUES (2, 'Bob', 17)",
    );
    provider.execute(
      "INSERT INTO users (id, name, age) VALUES (3, 'Cara', 25)",
    );
  });

  tearDown(() async {
    await provider.disposeAsync();
  });

  Queryable<Map<String, Object?>> users() {
    return Queryable<Map<String, Object?>>(
      provider: provider,
      table: 'users',
      reader: (Map<String, Object?> row) => row,
    );
  }

  test('SQL-backed aggregate accepts an Expr fold', () {
    final result = users().aggregate_<int>(
      seed: 0,
      func: Expr.lambda(
        <Expr>[Expr.param('total'), Expr.param('user')],
        Expr.binary(
          '+',
          Expr.param('total'),
          Expr.member(Expr.param('user'), 'age'),
        ),
      ),
    );

    expect(result, 67);
  });

  test('groupBy after a closure projection uses projected values', () {
    final grouped = users()
        .select_<String>((Map<String, Object?> user) => user['name']! as String)
        .groupBy_<int>(keySelector: (String name) => name.length)
        .toList();

    expect(grouped, hasLength(2));
    expect(grouped.map((group) => group.key), containsAll(<int>[3, 4]));
    expect(
      grouped.expand((group) => group),
      containsAll(<String>['Ana', 'Bob', 'Cara']),
    );
  });

  test('selectMany cross join uses a projected outer value', () {
    final projected = users().select_<String>(
      (Map<String, Object?> user) => user['name']! as String,
    );
    final inner = <String>['!', '?'].asQueryable();
    final values = projected
        .selectMany_<String, String>(
          inner: inner,
          resultSelector: (String name, String suffix) => '$name$suffix',
        )
        .toList_();

    expect(values, <String>['Ana!', 'Ana?', 'Bob!', 'Bob?', 'Cara!', 'Cara?']);
  });
}
