import 'package:d_rocket/d_rocket.dart';
import 'package:test/test.dart';

import '../fixtures/value_model.dart';
import '../fixtures/nested_value_child.dart';
import '../fixtures/nested_value_parent.dart';

void main() {
  group('ValueEquality', () {
    test('compares nested JSON-like values deeply', () {
      expect(
        ValueEquality.equals(
          <String, Object?>{
            'id': 1,
            'items': <Object?>[
              true,
              <String, Object?>{'name': 'A'}
            ],
          },
          <String, Object?>{
            'items': <Object?>[
              true,
              <String, Object?>{'name': 'A'}
            ],
            'id': 1,
          },
        ),
        isTrue,
      );
    });

    test('compares sets without depending on insertion order', () {
      expect(
        ValueEquality.equals(<String>{'a', 'b'}, <String>{'b', 'a'}),
        isTrue,
      );
      expect(ValueEquality.equals(<String>{'a'}, <String>{'b'}), isFalse);
    });

    test('produces equal hashes for equal nested values', () {
      final Object left = <String, Object?>{
        'b': <int>[2, 3],
        'a': 'value',
      };
      final Object right = <String, Object?>{
        'a': 'value',
        'b': <int>[2, 3],
      };
      expect(ValueEquality.hash(left), ValueEquality.hash(right));
    });
  });

  test('Serializable exposes opt-in value model flags', () {
    const Serializable annotation =
        Serializable(copyWith: true, deepCopy: true, equality: true);
    expect(annotation.copyWith, isTrue);
    expect(annotation.deepCopy, isTrue);
    expect(annotation.equality, isTrue);
  });

  test('generated deepCopy clones collection fields', () {
    const ValueModel original = ValueModel(
      id: 'customer-1',
      description: 'Customer',
      labels: <String>['priority'],
    );

    final ValueModel copy = original.deepCopy();

    expect(copy, equals(original));
    expect(identical(copy, original), isFalse);
    expect(identical(copy.labels, original.labels), isFalse);
  });

  test('generated deepCopy clones registered nested models', () {
    registerNestedValueChildSerializer();
    registerNestedValueParentSerializer();
    const NestedValueParent original = NestedValueParent(
      child: NestedValueChild(name: 'root'),
      children: <NestedValueChild>[NestedValueChild(name: 'child')],
      nullableChild: NestedValueChild(name: 'optional'),
      nullableChildren: <NestedValueChild>[
        NestedValueChild(name: 'optional-list')
      ],
    );

    final NestedValueParent copy = original.deepCopy();

    expect(copy.child.name, 'root');
    expect(identical(copy.child, original.child), isFalse);
    expect(identical(copy.children, original.children), isFalse);
    expect(identical(copy.children.single, original.children.single), isFalse);
    expect(identical(copy.nullableChild, original.nullableChild), isFalse);
    expect(
        identical(copy.nullableChildren, original.nullableChildren), isFalse);
    expect(copy.nullableChildren?.single.name, 'optional-list');
  });
}
