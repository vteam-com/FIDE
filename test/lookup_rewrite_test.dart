import 'package:fcheck/fcheck.dart' as fcheck;
import 'package:fide/models/arb_keys.dart';
import 'package:fide/models/hardcoded_string.dart';
import 'package:fide/models/l10n_config.dart';
import 'package:fide/models/lookup_field.dart';
import 'package:fide/models/lookup_rewrite.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const path = '/app/lib/tab.dart';
  const content = '''
class Pair {
  const Pair({required this.label});
  final String label;
}

class Tab {
  const Tab({required this.inner});
  final Pair inner;
}

final tab = Tab(inner: const Pair(label: 'Hi'));
''';
  const outer = "const Pair(label: 'Hi')";
  const hi = "'Hi'";

  /// The field [name] of [className], its type the first [type] after
  /// [declaration], filled by [arguments].
  LookupField field(
    String className,
    String name,
    String declaration,
    String type,
    List<String> arguments,
  ) => LookupField(
    className: className,
    name: name,
    path: path,
    typeOffset: content.indexOf('$type $name', content.indexOf(declaration)),
    typeLength: type.length,
    arguments: [
      for (final source in arguments)
        (
          path: path,
          offset: content.indexOf(source),
          length: source.length,
          source: source,
        ),
    ],
    reads: const [],
  );

  test('a value passed on as is keeps the edits made inside it, such as '
      'the const a nested localized string drops', () {
    final string = HardcodedString(
      path: path,
      line: 11,
      site: fcheck.HardcodedStringSite(
        offset: content.indexOf(hi),
        length: hi.length,
        textParts: const ['Hi'],
        interpolations: const [],
        isWidgetOutput: false,
        constKeywordOffsets: [content.indexOf(outer)],
      ),
    );
    final keys = ArbKeys({});

    final result = LookupRewrite(
      fields: [
        // Tab.inner isn't a String, but its value is passed on as is
        field('Tab', 'inner', 'class Tab', 'Pair', [outer]),
        field('Pair', 'label', 'class Pair', 'String', [hi]),
      ],
      contents: {path: content},
      config: const L10nConfig(),
      importUri: 'app_localizations.dart',
    ).apply([string], keys);
    final key = keys.added.keys.single;

    expect(result.localized, 1);
    expect(
      result.contents[path],
      contains('Tab(inner: (_) => Pair(label: (l10n) => l10n.$key))'),
    );
  });
}
