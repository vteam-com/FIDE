import 'package:fide/models/editor_search.dart';
import 'package:fide/models/search_options.dart';
import 'package:fide/services/code_formatter.dart';
import 'package:fide/services/process_runner.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('EditorSearch', () {
    test('finds case-insensitive and whole-word matches', () {
      const text = 'Foo foo food barfoo';

      expect(EditorSearch.findMatches(text, 'foo'), [0, 4, 8, 16]);
      expect(
        EditorSearch.findMatches(
          text,
          'foo',
          options: const SearchOptions(matchCase: true),
        ),
        [4, 8, 16],
      );
      expect(
        EditorSearch.findMatches(
          text,
          'foo',
          options: const SearchOptions(wholeWord: true),
        ),
        [0, 4],
      );
    });

    test('steps from the caret, wrapping around the matches', () {
      final search = EditorSearch()..run('a a a', 'a');
      expect(search.currentIndex, 0);

      search.step('a a a', 0);
      expect(search.currentIndex, 1);
      search.step('a a a', 4);
      expect(search.currentIndex, 0);
      search.step('a a a', 0, backward: true);
      expect(search.currentIndex, 2);
      search.step('a a a', 3, backward: true);
      expect(search.currentIndex, 1);

      // Stepping searches the edited text, not the stale matches
      search.step('xx a', 0);
      expect(search.matches, [3]);
      expect(search.currentIndex, 0);

      search.run('a a a', '');
      expect(search.hasMatches, false);
      expect(search.currentIndex, EditorSearch.noMatch);
    });

    test('replaces every match, skipping overlapping ones', () {
      expect(EditorSearch.replaceAll('Foo foo food', 'foo', 'bar'), (
        text: 'bar bar bard',
        count: 3,
      ));
      expect(
        EditorSearch.replaceAll(
          'Foo foo food',
          'foo',
          'x',
          options: const SearchOptions(wholeWord: true),
        ),
        (text: 'x x food', count: 2),
      );
      expect(EditorSearch.replaceAll('aaa', 'aa', 'b'), (text: 'ba', count: 1));
      expect(EditorSearch.replaceAll('abc', '', 'x'), (text: 'abc', count: 0));
    });

    test('names the files only when more than one', () {
      expect(EditorSearch.replacedMessage(1), 'Replaced 1 occurrence');
      expect(
        EditorSearch.replacedMessage(3, fileCount: 2),
        'Replaced 3 occurrences in 2 files',
      );
    });

    test('starts at the first match from the caret, wrapping', () {
      final search = EditorSearch()..run('a a a', 'a', fromOffset: 1);
      expect(search.currentIndex, 1);

      search.run('a a a', 'a', fromOffset: 5);
      expect(search.currentIndex, 0);
    });

    test('seeds from single-line selections only', () {
      expect(EditorSearch.seedFrom('foo'), 'foo');
      expect(EditorSearch.seedFrom('foo\nbar'), '');
    });
  });

  group('CodeFormatter', () {
    test('formats JSON and ARB only alongside Dart', () {
      expect(CodeFormatter.canFormat('a/b.dart'), true);
      expect(CodeFormatter.canFormat('a/app_en.ARB'), true);
      expect(CodeFormatter.canFormat('a/b.yaml'), false);
    });

    test('formats the given text, not the file on disk', () async {
      const formatter = CodeFormatter(ProcessRunner());

      expect(await formatter.format('app_en.arb', '{"a":1}'), '{\n  "a": 1\n}');
      expect(
        await formatter.format('lib/x.dart', 'void main(){print(1);}'),
        'void main() {\n  print(1);\n}\n',
      );
      await expectLater(
        formatter.format('lib/x.dart', 'void main( {'),
        throwsA(isA<Exception>()),
      );
    });
  });
}
