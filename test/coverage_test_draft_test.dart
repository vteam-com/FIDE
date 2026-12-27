import 'package:fide/constants/app_strings.dart';
import 'package:fide/services/coverage_test_draft.dart';
import 'package:flutter_test/flutter_test.dart';

import 'coverage_test_support.dart';

void main() {
  /// The rule a test file whose `main` holds [body] breaks.
  String? problemOf(String body) =>
      CoverageTestDraft.read('void main() {\n$body\n}')!.problem;

  test('reads a fenced test file, or a bare one, and nothing else', () {
    expect(CoverageTestDraft.read(cartTestReply)?.problem, isNull);
    expect(
      CoverageTestDraft.read("void main() { test('a', () => expect(1, 1)); }"),
      isNotNull,
    );
    expect(CoverageTestDraft.read('Here is what I would do.'), isNull);
  });

  test('refuses a test unfit to keep, saying why', () {
    expect(problemOf(''), AiStrings.aiTestHasNoTest);
    expect(
      problemOf("test('a', () { run(); });"),
      AiStrings.aiTestChecksNothing,
    );
    expect(
      problemOf(
        "test('a', () async { await Process.start('dart', []); expect(1, 1); });",
      ),
      AiStrings.aiTestStartsProcess,
    );
    expect(
      problemOf(
        "test('a', () async { while (!ready) { await tick(); } expect(1, 1); });",
      ),
      AiStrings.aiTestLoops,
    );
    expect(
      problemOf("test('a', () => expect(1, 1), skip: true);"),
      AiStrings.aiTestSkips,
    );
    expect(
      problemOf(
        "test('a', () { Directory.systemTemp.createTempSync('x'); expect(1, 1); });",
      ),
      AiStrings.aiTestLeavesFiles,
    );
  });

  test('leaves the declaration, which the group names, out of the names', () {
    final draft = CoverageTestDraft.read('''
void main() {
  test('Cart.total is zero', () => expect(1, 1));
  test('total adds up', () => expect(1, 1));
  test('totals differ', () => expect(1, 1));
}
''')!.withoutNames(['Cart.total']);

    final added = draft.addedTo(
      'void main() {}',
      group: 'Cart.total coverage',
      libraryUri: 'package:shop/cart.dart',
    );
    expect(added, contains("test('is zero'"));
    expect(added, contains("test('adds up'"));
    expect(added, contains("test('totals differ'"));
  });

  test('drops the tests a run says failed, keeping the others', () {
    final draft = CoverageTestDraft.read('''
void main() {
  test('right', () => expect(1, 1));
  test('wrong', () => expect(1, 2));
}
''')!;

    final kept = draft.withoutFailed('00:01 +1 -1: Cart coverage wrong [E]')!;

    final added = kept.addedTo(
      'void main() {}',
      group: 'Cart coverage',
      libraryUri: 'package:shop/cart.dart',
    );
    expect(added, contains("test('right'"));
    expect(added, isNot(contains("test('wrong'")));
    expect(draft.withoutFailed('right [E] wrong [E]'), isNull);
    expect(draft.withoutFailed('Compilation failed'), isNull);
  });

  test('adds the tests in a group of their own, the helpers after main and '
      'each import once', () {
    const existing = '''
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('old', () => expect(1, 1));
}
''';
    final draft = CoverageTestDraft.read('''
import 'package:test/test.dart';
import 'package:shop/cart.dart';

class FakeStore {}

void main() {
  test('new', () => expect(Cart().total(), 0));
}
''')!;

    final added = draft.addedTo(
      existing,
      group: 'Cart.total coverage',
      libraryUri: 'package:shop/cart.dart',
    );

    expect("import 'package:shop/cart.dart';".allMatches(added), hasLength(1));
    expect(added, isNot(contains('package:test/test.dart')));
    expect('flutter_test.dart'.allMatches(added), hasLength(1));
    expect(
      added.indexOf("test('old'"),
      lessThan(added.indexOf("group('Cart.total coverage'")),
    );
    expect(
      added.indexOf("test('new'"),
      lessThan(added.indexOf('class FakeStore {}')),
    );
    expect('void main()'.allMatches(added), hasLength(1));
  });
}
