import 'package:fide/constants/code_taxonomy.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/models/declared_class.dart';
import 'package:fide/services/widget_kinds.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('resolves widgets and states through the project classes by name, '
      'never by their names', () {
    final kinds = WidgetKinds.ofUnits([
      parseDart('''
abstract class AppCard extends StatelessWidget {}
class Banner extends AppCard {}
class Panel extends StatefulWidget {}
abstract class AppState<T> extends State<T> {}
class _PanelState extends AppState<Panel> {}
class WidgetFactory {}
class GameState extends ChangeNotifier {}
''').unit,
    ]);

    expect(kinds.widgets, {'AppCard', 'Banner', 'Panel'});
    expect(kinds.isState('_PanelState'), isTrue);
    expect(kinds.widgetOf('_PanelState'), 'Panel');
    expect(kinds.isWidgetOrState('WidgetFactory'), isFalse);
    expect(kinds.isWidgetOrState('GameState'), isFalse);
  });

  test('a framework class a test declares again ends the chain', () {
    final kinds = WidgetKinds(const [
      DeclaredClass('Widget'),
      DeclaredClass('StatelessWidget', superclass: 'Widget'),
      DeclaredClass('Card', superclass: 'StatelessWidget'),
    ]);

    expect(kinds.isWidget('Card'), isTrue);
    expect(kinds.isWidget('StatelessWidget'), isTrue);
  });

  test('a cycle of classes is no widget', () {
    final kinds = WidgetKinds(const [
      DeclaredClass('A', superclass: 'B'),
      DeclaredClass('B', superclass: 'A'),
    ]);

    expect(kinds.widgets, isEmpty);
  });

  test('a view name loses its view words', () {
    expect(CodeTaxonomy.isViewName('ViewAccounts'), isTrue);
    expect(CodeTaxonomy.isViewName('Viewer'), isFalse);
    expect(CodeTaxonomy.withoutViewWords('HomeScreen'), 'Home');
    expect(CodeTaxonomy.withoutViewWords('ViewAccounts'), 'Accounts');
  });
}
