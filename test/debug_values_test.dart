import 'package:fide/services/debug_values.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vm_service/vm_service.dart' as vm;

void main() {
  vm.InstanceRef ref(
    String kind, {
    String? text,
    String className = 'Object',
    int? length,
    bool truncated = false,
  }) => vm.InstanceRef(
    id: 'objects/1',
    kind: kind,
    classRef: vm.ClassRef(id: 'classes/1', name: className),
    valueAsString: text,
    valueAsStringIsTruncated: truncated,
    length: length,
  );

  test('writes a plain value as its text, a string quoted', () {
    expect(DebugValues.describe(ref(vm.InstanceKind.kInt, text: '3')), '3');
    expect(
      DebugValues.describe(ref(vm.InstanceKind.kNull, text: 'null')),
      'null',
    );
    expect(
      DebugValues.describe(ref(vm.InstanceKind.kString, text: 'hi')),
      '"hi"',
    );
    expect(
      DebugValues.describe(
        ref(vm.InstanceKind.kString, text: 'long', truncated: true),
      ),
      '"long…"',
    );
  });

  test('writes a collection as its class and length', () {
    expect(
      DebugValues.describe(
        ref(vm.InstanceKind.kList, className: '_GrowableList', length: 2),
      ),
      '_GrowableList (2)',
    );
  });

  test('writes another object as its class', () {
    expect(
      DebugValues.describe(
        ref(vm.InstanceKind.kPlainInstance, className: 'Counter'),
      ),
      'Counter',
    );
  });

  test('only an object with fields opens', () {
    expect(
      DebugValues.variable(
        'n',
        ref(vm.InstanceKind.kInt, text: '1'),
      ).childrenId,
      isNull,
    );
    final counter = DebugValues.variable(
      'counter',
      ref(vm.InstanceKind.kPlainInstance, className: 'Counter'),
    );
    expect(counter.childrenId, 'objects/1');
  });

  test('a value the VM no longer has says so', () {
    final variable = DebugValues.variable(
      'gone',
      vm.Sentinel(
        kind: vm.SentinelKind.kOptimizedOut,
        valueAsString: '<optimized out>',
      ),
    );

    expect(variable.value, '<optimized out>');
    expect(variable.childrenId, isNull);
  });

  test('lists the fields, elements and entries of an object', () {
    final object = vm.Instance(
      id: 'objects/2',
      kind: vm.InstanceKind.kPlainInstance,
      fields: [
        vm.BoundField(
          decl: vm.FieldRef(name: 'count', id: 'fields/1'),
          value: ref(vm.InstanceKind.kInt, text: '4'),
        ),
      ],
      elements: [ref(vm.InstanceKind.kBool, text: 'true')],
      associations: [
        vm.MapAssociation(
          key: ref(vm.InstanceKind.kString, text: 'k'),
          value: ref(vm.InstanceKind.kDouble, text: '1.5'),
        ),
      ],
    );

    expect(
      [
        for (final child in DebugValues.childrenOf(object))
          '${child.name}: ${child.value}',
      ],
      ['count: 4', '[0]: true', '["k"]: 1.5'],
    );
  });
}
