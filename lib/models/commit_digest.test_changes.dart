part of 'commit_digest.dart';

/// What a [CommitDigest] reads of the tests a change adds or removes:
/// their names, under the groups holding them, and the lines of code the
/// coverage report says the tests run.
abstract final class _TestChanges {
  /// The folders holding tests.
  static const List<String> _testFolders = ['test/', 'integration_test/'];

  /// A coverage report's count of the lines run of a file, the count in
  /// group 1.
  static final RegExp _linesHit = RegExp(r'^LH:(\d+)$');

  /// A test or group: `test(`, `testWidgets(`, `group(`; the function in
  /// the group [_function], what follows the parenthesis in [_arguments].
  static final RegExp _testCall = RegExp(
    r'\b(?<function>test|testWidgets|group)\(\s*(?<arguments>.*)$',
  );

  /// The group of [_testCall] holding the function called.
  static const String _function = 'function';

  /// The group of [_testCall] holding what follows the parenthesis.
  static const String _arguments = 'arguments';

  /// The function declaring a group of tests.
  static const String _group = 'group';

  /// The spaces a line starts with.
  static final RegExp _indent = RegExp(r'^\s*');

  /// A string literal, single or double quoted, its text in the group
  /// [_literalText].
  static final RegExp _stringLiteral = RegExp(
    r"""^\s*(?<quote>['"])(?<text>(?:(?!\k<quote>)[^\\]|\\.)*)\k<quote>""",
  );

  /// The group of [_stringLiteral] holding the literal's text.
  static const String _literalText = 'text';

  /// A Dart escape in a test name: `\$`, `\'`.
  static final RegExp _escape = RegExp(r'\\(.)');

  /// Whether [file] is a test.
  static bool isTest(FileDiff file) => _testFolders.any(file.path.startsWith);

  /// Whether [file] is a coverage report.
  static bool isCoverageReport(FileDiff file) =>
      file.path.endsWith(GeneratedFiles.lcovName);

  /// How many more lines the tests run by the coverage reports among
  /// [files], fewer when negative: the lines run each report counts
  /// after the change, less those it counted before.
  static int linesRunGained(List<FileDiff> files) {
    var gained = 0;
    for (final line in files.where(isCoverageReport).expand((f) => f.lines)) {
      if (!line.isAdded && !line.isRemoved) continue;
      final hit = _linesHit.firstMatch(line.code);
      if (hit == null) continue;
      final count = int.parse(hit.group(1)!);
      gained += line.isAdded ? count : -count;
    }
    return gained;
  }

  /// The names of the tests [file] adds, or removes when not [added],
  /// each after the names of the groups it adds around it, as
  /// `flutter test` names them; a group holding none of them named
  /// alone; those moved left out.
  static List<String> names(FileDiff file, {required bool added}) {
    final lines = [
      for (final line in file.lines)
        if ((added ? line.isAdded : line.isRemoved) && !line.isTold) line.text,
    ];
    final entries = <({String name, bool isGroup, int depth})>[];
    final groups = <({int indent, String name})>[];
    for (var i = 0; i < lines.length; i++) {
      final call = _testCall.firstMatch(lines[i]);
      if (call == null) continue;
      final indent = _indent.firstMatch(lines[i])!.end;
      var (name, continues) = _leadingStrings(call.namedGroup(_arguments)!);
      while (continues && i + 1 < lines.length) {
        final (more, goesOn) = _leadingStrings(lines[i + 1]);
        if (more.isEmpty) break;
        name += more;
        continues = goesOn;
        i++;
      }
      if (name.isEmpty) continue;
      while (groups.isNotEmpty && groups.last.indent >= indent) {
        groups.removeLast();
      }
      final isGroup = call.namedGroup(_function) == _group;
      entries.add((
        name: [for (final group in groups) group.name, name].join(' '),
        isGroup: isGroup,
        depth: groups.length,
      ));
      if (isGroup) groups.add((indent: indent, name: name));
    }
    return [
      for (final (index, entry) in entries.indexed)
        if (!entry.isGroup ||
            !entries
                .skip(index + 1)
                .takeWhile((next) => next.depth > entry.depth)
                .any((next) => !next.isGroup))
          entry.name,
    ];
  }

  /// The text of the string literals [code] starts with, joined, and
  /// whether they end the line, so the text may go on on the next one.
  static (String, bool) _leadingStrings(String code) {
    final text = StringBuffer();
    var rest = code;
    for (
      var literal = _stringLiteral.firstMatch(rest);
      literal != null;
      literal = _stringLiteral.firstMatch(rest)
    ) {
      text.write(
        literal
            .namedGroup(_literalText)!
            .replaceAllMapped(_escape, (m) => m.group(1)!),
      );
      rest = rest.substring(literal.end);
    }
    return (text.toString(), rest.trim().isEmpty);
  }
}
