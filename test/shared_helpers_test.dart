import 'package:analyzer/dart/ast/ast.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/models/json_map.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/models/unique_name.dart';
import 'package:fide/services/agent_reports.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('jsonMapOf', () {
    test('reads a JSON object', () {
      expect(jsonMapOf('{"a": 1}'), {'a': 1});
    });

    test('is null for anything but a JSON object', () {
      expect(jsonMapOf('[1]'), isNull);
      expect(jsonMapOf('{"a": '), isNull);
    });
  });

  test('uriLiteralsOf lists a directive\'s URI, then its conditional ones', () {
    final directive = parseDart(
      "import 'a.dart' if (dart.library.io) 'b.dart';",
    ).unit.directives.whereType<NamespaceDirective>().single;

    expect(uriLiteralsOf(directive).map((uri) => uri.stringValue), [
      'a.dart',
      'b.dart',
    ]);
  });

  test('SourceLocation.shownIn writes the path relative to the root', () {
    const location = SourceLocation('/p/lib/a.dart', 12, column: 5);

    expect(location.shownIn('/p'), 'lib/a.dart:12');
    expect(location.shownIn('/p', withColumn: true), 'lib/a.dart:12:5');
  });

  test('AgentReports.listed counts what it leaves out', () {
    expect(AgentReports.listed(['a', 'b', 'c'], 2), ['a', 'b', '… and 1 more']);
    expect(AgentReports.listed(['a'], 2), ['a']);
    expect(AgentReports.moreThan(2, listed: 2), isNull);
  });

  test('anyWholeIdentifier matches whole names only', () {
    final names = anyWholeIdentifier(['Cart', r'$id']);

    expect(names.hasMatch('final Cart cart;'), isTrue);
    expect(names.hasMatch(r'a.$id'), isTrue);
    expect(names.hasMatch('CartScreen and my_\$idx'), isFalse);
  });
}
