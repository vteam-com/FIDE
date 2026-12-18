import 'package:fide/models/inspector_property.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/services/inspector_json.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('InspectorJson.node', () {
    test('reads a summary tree: class, creation place, text, children', () {
      final root = InspectorJson.node({
        'description': '[root]',
        'widgetRuntimeType': 'RootWidget',
        'valueId': 'inspector-0',
        'children': [
          {
            'description': 'Text',
            'widgetRuntimeType': 'Text',
            'valueId': 'inspector-1',
            'textPreview': 'Hello',
            'creationLocation': {
              'file': 'file:///p/lib/main.dart',
              'line': 12,
              'column': 7,
              'name': null,
            },
            'createdByLocalProject': true,
            'children': <Object?>[],
          },
          // Not a widget node: no id
          {'description': 'note'},
        ],
      });

      expect(root?.id, 'inspector-0');
      expect(root?.type, 'RootWidget');
      expect(root?.location, isNull);
      final text = root!.children.single;
      expect(text.type, 'Text');
      expect(text.text, 'Hello');
      expect(
        text.location,
        const SourceLocation('/p/lib/main.dart', 12, column: 7),
      );
      expect(
        [for (final node in root.all) node.id],
        ['inspector-0', 'inspector-1'],
      );
    });

    test('gives a text drawn to the lowest widget alone', () {
      final expanded = InspectorJson.node({
        'valueId': 'inspector-6',
        'widgetRuntimeType': 'Expanded',
        'textPreview': 'Hello',
        'children': [
          {
            'valueId': 'inspector-7',
            'widgetRuntimeType': 'Text',
            'textPreview': 'Hello',
          },
        ],
      });

      expect(expanded?.text, isNull);
      expect(expanded?.children.single.text, 'Hello');
    });

    test('leaves out a creation place outside a file', () {
      final node = InspectorJson.node({
        'valueId': 'inspector-2',
        'widgetRuntimeType': 'Padding',
        'creationLocation': {'file': 'org-dartlang-sdk:///x.dart', 'line': 1},
      });

      expect(node?.location, isNull);
    });

    test('is null for no node', () {
      expect(InspectorJson.node(null), isNull);
      expect(InspectorJson.node(const <String, Object?>{}), isNull);
    });
  });

  test('InspectorJson.details reads the properties shown and the layout', () {
    final details = InspectorJson.details(
      'inspector-1',
      {
        'properties': [
          {'name': 'padding', 'description': 'EdgeInsets.all(8.0)'},
          {'name': 'key', 'description': 'null', 'level': 'hidden'},
          {'name': 'textAlign', 'description': 'null', 'level': 'fine'},
          {'description': 'no name'},
        ],
      },
      {
        'size': {'width': '390.0', 'height': '48.5'},
        'constraints': {'description': 'BoxConstraints(w=390.0, h=Infinity)'},
        'flexFactor': 1,
        'flexFit': 'tight',
      },
    );

    expect(details.id, 'inspector-1');
    expect(details.properties, const [
      InspectorProperty('padding', 'EdgeInsets.all(8.0)'),
    ]);
    expect(details.width, 390);
    expect(details.height, 48.5);
    expect(details.constraints, 'BoxConstraints(w=390.0, h=Infinity)');
    expect(details.flexFactor, 1);
    expect(details.flexFit, 'tight');
  });
}
