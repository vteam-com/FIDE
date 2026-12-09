part of 'commit_digest.dart';

/// Writes a [CommitDigest] as the text the model reads, each section cut
/// to its share of [CommitDigest.maxChars], the changes taking the rest.
class _DigestFormatter {
  /// Writes [_digest].
  const _DigestFormatter(this._digest);

  /// Share of [CommitDigest.maxChars] the list of files changed takes at
  /// most.
  static const double _statShare = 0.2;

  /// Share of [CommitDigest.maxChars] the documentation added takes at
  /// most.
  static const double _docsShare = 0.2;

  /// Share of [CommitDigest.maxChars] the declarations added take at most.
  static const double _declarationsShare = 0.25;

  /// Share of [CommitDigest.maxChars] the names of the tests added take at
  /// most.
  static const double _testsShare = 0.1;

  /// Share of [CommitDigest.maxChars] each of the declarations removed,
  /// renamed, the code moved and the tests removed takes at most.
  static const double _minorShare = 0.05;

  /// Fewest characters of a file's diff the changes section shows.
  static const int _minFileShare = 600;

  /// The starts of the lines the changes section leaves out: comments
  /// and directives.
  static const List<String> _notCode = ['//', 'import ', 'export ', 'part '];

  /// The bar graph ending a line of `git diff --stat`, the count kept in
  /// group 1.
  static final RegExp _statBars = RegExp(
    r'(\|\s+\d+)\s+[+-]+$',
    multiLine: true,
  );

  /// Most characters of a declaration's first sentence.
  static const int _maxSentenceChars = 160;

  /// The extensions of documentation files.
  static const Set<String> _docExtensions = {'.md', '.markdown'};

  /// The folders holding tests.
  static const List<String> _testFolders = ['test/', 'integration_test/'];

  /// What starts a private name.
  static const String _private = DartDeclarationLine.privatePrefix;

  /// Where a declaration in no type is.
  static const String _topLevel = 'the top level';

  /// A test or group: `test(`, `testWidgets(`, `group(`; what follows
  /// the parenthesis in group 1.
  static final RegExp _testCall = RegExp(
    r'\b(?:test|testWidgets|group)\(\s*(.*)$',
  );

  /// A string literal, single or double quoted, its text in the group
  /// [_literalText].
  static final RegExp _stringLiteral = RegExp(
    r"""^\s*(?<quote>['"])(?<text>(?:(?!\k<quote>)[^\\]|\\.)*)\k<quote>""",
  );

  /// The group of [_stringLiteral] holding the literal's text.
  static const String _literalText = 'text';

  /// A Dart escape in a test name: `\$`, `\'`.
  static final RegExp _escape = RegExp(r'\\(.)');

  /// The end of a sentence.
  static final RegExp _sentenceEnd = RegExp(r'\.(?:\s|$)');

  /// A dartdoc reference: `[FileMove]`; the name in group 1.
  static final RegExp _reference = RegExp(r'\[([\w.]+)\]');

  final CommitDigest _digest;

  /// The diff's files.
  List<FileDiff> get _files => _digest._diff.files;

  /// The most the model reads.
  int get _maxChars => _digest.maxChars;

  /// The digest the model reads.
  String get text {
    final sections = [
      _section(
        'Files changed',
        _digest._diff.stat.replaceAllMapped(_statBars, (m) => m.group(1)!),
        _statShare,
      ),
      _section('Documentation added', _docs(), _docsShare),
      _section(
        'Declarations added, with the first sentence of their documentation',
        _declarations(added: true),
        _declarationsShare,
      ),
      _section(
        'Declarations removed',
        _declarations(added: false),
        _minorShare,
      ),
      _section(AppStrings.renamed, _renamed(), _minorShare),
      _section('Moved without change', _moved(), _minorShare),
      _section('Tests added', _tests(added: true), _testsShare),
      _section('Tests removed', _tests(added: false), _minorShare),
    ].where((section) => section.isNotEmpty).toList();
    final used = sections.fold(0, (sum, section) => sum + section.length);
    final changes = _changes(_maxChars - used);
    return [
      ...sections,
      if (changes.isNotEmpty) 'Changes:\n$changes',
    ].join('\n\n').truncated(_maxChars);
  }

  /// The source files, not documentation nor tests, most changed first.
  List<FileDiff> get _sources => [
    for (final file in _files)
      if (!_isDoc(file) && !_isTest(file)) file,
  ]..sort((a, b) => b.added.length.compareTo(a.added.length));

  /// The code lines the source files change, most changed file first,
  /// each file taking an equal share of [budget], at least
  /// [_minFileShare], as long as [budget] lasts; directives, comments,
  /// blank lines and the lines moved or renamed left out, as the other
  /// sections tell them.
  String _changes(int budget) {
    final shown = [
      for (final file in _sources)
        if (!file.isDeleted)
          if ([
                for (final line in file.changed)
                  if (_isCode(line.substring(1).trim())) line,
              ]
              case final lines when lines.isNotEmpty)
            '${file.path}\n${lines.join('\n')}',
    ];
    if (shown.isEmpty || budget < _minFileShare) return '';
    final share = max(budget ~/ shown.length, _minFileShare);
    return shown
        .take(budget ~/ share)
        .map((file) => file.truncated(share))
        .join('\n');
  }

  /// Each documented public declaration the source files add, or remove
  /// when not [added], with the first sentence of its documentation,
  /// under its file; those moved or renamed left out, and a removed one
  /// still declared elsewhere.
  String _declarations({required bool added}) {
    final stillDeclared = added
        ? const <String>{}
        : {
            for (final file in _files)
              for (final line in file.lines)
                if (line.isAdded) ?DartDeclarationLine.publicName(line.code),
          };
    return [
      for (final file in _sources)
        if ([
              for (final (:line, :name, :doc) in _documented(
                file,
                added: added,
              ))
                if (!line.isTold && !stillDeclared.contains(name))
                  '- $name: $doc',
            ]
            case final declared when declared.isNotEmpty)
          '${file.path}\n${declared.join('\n')}',
    ].join('\n');
  }

  /// The lines the documentation files add, but those moved.
  ///
  /// Only the lines added anew, when there are: an edited line mostly
  /// repeats what was there.
  String _docs() {
    final docs = _files.where(_isDoc);
    String linesOf(List<String> Function(FileDiff file) pick) => [
      for (final file in docs)
        for (final line in pick(file))
          if (line.trim().isNotEmpty) line.trim(),
    ].join('\n');
    final fresh = linesOf((file) => file.addedAnew);
    return fresh.isNotEmpty ? fresh : linesOf((file) => file.added);
  }

  /// The code moved unchanged, by the places it moved between, with the
  /// documented public declarations it carries and the types they leave
  /// and join.
  String _moved() => [
    for (final MapEntry(key: (:from, :to), value: lines)
        in _digest._matches.moves.entries)
      [
        '- ${from == to ? '${to.path}, within the file' : '${from.label} → ${to.label}'}: '
            '${lines.where((line) => line.isAdded && line.hasLetter).length} '
            'lines',
        for (final MapEntry(key: scopes, value: names) in _carried(
          from,
          to,
        ).entries)
          '${names.join(', ')}$scopes',
      ].join(', '),
  ].join('\n');

  /// The documented public declarations moved from [from] to [to], by the
  /// types they move from and to, as ` from Foo to the top level`; by an
  /// empty text when they stay in the same type.
  Map<String, List<String>> _carried(FileDiff from, FileDiff to) {
    final carried = <String, List<String>>{};
    for (final (:line, :name, doc: _) in _documented(to, added: true)) {
      if (line.movedFrom != from) continue;
      final (old, now) = (line.twin?.scope, line.scope);
      final scopes = old == now
          ? ''
          : ' from ${old ?? _topLevel} to ${now ?? _topLevel}';
      (carried[scopes] ??= []).add(name);
    }
    return carried;
  }

  /// The declarations renamed, old name first, saying when the new name
  /// makes one private or public.
  String _renamed() => [
    for (final (:from, :to) in _digest._matches.renames)
      '- $from → $to'
          '${to == '$_private$from'
              ? ' (made private)'
              : from == '$_private$to'
              ? ' (made public)'
              : ''}',
  ].join('\n');

  /// [body] under [title], cut to [share] of [CommitDigest.maxChars];
  /// empty when [body] is.
  String _section(String title, String body, double share) => body.isEmpty
      ? ''
      : '$title:\n$body'.truncated((_maxChars * share).floor());

  /// The names of the tests and groups the test files add, or remove when
  /// not [added], but those moved and those both added and removed, as
  /// a test whose first line changed.
  String _tests({required bool added}) {
    final other = _testNames(added: !added).toSet();
    return [
      for (final name in _testNames(added: added))
        if (!other.contains(name)) '- $name',
    ].join('\n');
  }

  /// The names of the tests and groups the test files add, or remove when
  /// not [added], but those moved.
  List<String> _testNames({required bool added}) {
    final names = <String>[];
    for (final file in _files.where(_isTest)) {
      final lines = [
        for (final line in file.lines)
          if ((added ? line.isAdded : line.isRemoved) && !line.isTold)
            line.text,
      ];
      for (var i = 0; i < lines.length; i++) {
        final call = _testCall.firstMatch(lines[i]);
        if (call == null) continue;
        var (name, continues) = _leadingStrings(call.group(1)!);
        while (continues && i + 1 < lines.length) {
          final (more, goesOn) = _leadingStrings(lines[i + 1]);
          if (more.isEmpty) break;
          name += more;
          continues = goesOn;
          i++;
        }
        if (name.isNotEmpty) names.add(name);
      }
    }
    return names;
  }

  /// The public declarations on [file]'s lines added, or removed when not
  /// [added], right after their documentation, with the first sentence
  /// of it.
  static List<({DiffLine line, String name, String doc})> _documented(
    FileDiff file, {
    required bool added,
  }) {
    final declared = <({DiffLine line, String name, String doc})>[];
    final doc = <String>[];
    for (final line in file.lines) {
      final code = line.code;
      if (added ? !line.isAdded : !line.isRemoved) {
        doc.clear();
      } else if (code.startsWith('///')) {
        doc.add(code.substring('///'.length).trim());
      } else if (!code.startsWith('@')) {
        if (DartDeclarationLine.publicName(code) case final name?
            when doc.isNotEmpty) {
          declared.add((
            line: line,
            name: name,
            doc: _firstSentence(doc.join(' ')),
          ));
        }
        doc.clear();
      }
    }
    return declared;
  }

  /// [doc]'s first sentence, its references as plain names, cut to
  /// [_maxSentenceChars].
  static String _firstSentence(String doc) {
    final plain = doc.replaceAllMapped(_reference, (m) => m.group(1)!);
    final end = _sentenceEnd.firstMatch(plain);
    return (end == null ? plain : plain.substring(0, end.start + 1)).truncated(
      _maxSentenceChars,
    );
  }

  /// Whether [code], a changed line without its sign, is code the
  /// changes section shows: not blank, a comment nor a directive.
  static bool _isCode(String code) =>
      code.isNotEmpty && !_notCode.any(code.startsWith);

  /// Whether [file] is documentation.
  static bool _isDoc(FileDiff file) =>
      _docExtensions.any(file.path.toLowerCase().endsWith);

  /// Whether [file] is a test.
  static bool _isTest(FileDiff file) => _testFolders.any(file.path.startsWith);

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
