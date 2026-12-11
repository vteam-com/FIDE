import 'package:fide/models/stateless_widget_code.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('source writes the widget, its fields and its build', () {
    const code = StatelessWidgetCode(
      name: 'Label',
      doc: 'A label.',
      constructorDoc: 'Creates the label.',
      directives: ["import 'package:flutter/material.dart';"],
      fields: [
        WidgetFieldCode(
          name: 'data',
          type: 'String',
          doc: 'The text.',
          isPositional: true,
        ),
        WidgetFieldCode(
          name: 'color',
          type: 'Color',
          doc: 'Its color.',
          isRequired: true,
        ),
      ],
      buildBody: '=> Text(data);',
    );

    expect(code.source, '''
import 'package:flutter/material.dart';

/// A label.
class Label extends StatelessWidget {
  /// Creates the label.
  const Label(this.data, {super.key, required this.color});

  /// The text.
  final String data;

  /// Its color.
  final Color color;

  @override
  Widget build(BuildContext context) => Text(data);
}
''');
  });
}
