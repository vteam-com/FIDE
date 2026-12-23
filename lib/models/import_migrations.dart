import 'package:analyzer/dart/ast/ast.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/models/text_edit.dart';

/// The libraries `dart fix` moved a project's imports away from, each to
/// the library it moved them to, such as `package:flutter/material.dart`
/// to `package:material_ui/material_ui.dart` once Flutter deprecated the
/// first: learned from the files `dart fix` changed ([learnedFrom]), then
/// applied to the files it skipped ([applyTo]), such as those ignoring
/// `deprecated_member_use`. Otherwise the old library's types meet the
/// new library's types of the same name, and the project no longer compiles.
class ImportMigrations {
  /// Creates the migrations moving each library of [targets]' keys to its
  /// value.
  const ImportMigrations(this.targets);

  /// The code `dart analyze` reports a deprecated library's import with.
  static const String deprecatedCode = 'deprecated_member_use';

  /// Learns the migrations from the files a fix changed, by path: [before]
  /// their text before it, [after] their text after it. A file where
  /// exactly one import or export went and exactly one came counts as one
  /// vote for moving the first library to the second, when the one that
  /// went was deprecated: on one of the lines, 1-based, [deprecatedLines]
  /// lists for its file ([deprecatedCode]'s). A library dart fix merely
  /// swapped, such as one left unused, never moves. Each library moves to
  /// the one most files moved it to, and a tie moves it nowhere.
  factory ImportMigrations.learnedFrom(
    Map<String, String> before,
    Map<String, String> after, {
    required Map<String, Set<int>> deprecatedLines,
  }) {
    final votes = <String, Map<String, int>>{};
    for (final MapEntry(key: path, value: old) in before.entries) {
      final now = after[path];
      if (now == null) continue;
      final had = _urisIn(old);
      final has = _urisIn(now);
      final gone = had.difference(has);
      final came = has.difference(had);
      if (gone.length != 1 || came.length != 1) continue;
      final deprecated = _urisOnLines(old, deprecatedLines[path] ?? const {});
      if (!deprecated.contains(gone.single)) continue;
      final counts = votes[gone.single] ??= {};
      counts[came.single] = (counts[came.single] ?? 0) + 1;
    }
    return ImportMigrations({
      for (final MapEntry(key: from, value: counts) in votes.entries)
        from: ?_winnerOf(counts),
    });
  }

  /// The new library of each library moved, by URI.
  final Map<String, String> targets;

  /// Whether no library moves.
  bool get isEmpty => targets.isEmpty;

  /// [content] with every import and export of a moved library naming its
  /// new library instead, its prefix, combinators and quotes kept; the
  /// same text when none does.
  String applyTo(String content) {
    if (isEmpty) return content;
    final edits = <TextEdit>[
      for (final directive in _namespaceDirectivesIn(content))
        if (directive.uri case final SimpleStringLiteral literal)
          if (targets[literal.value] case final target?)
            TextEdit.range(literal.contentsOffset, literal.contentsEnd, target),
    ];
    return TextEdit.applyAll(content, edits);
  }

  /// The URIs [content]'s imports and exports name.
  static Set<String> _urisIn(String content) => {
    for (final directive in _namespaceDirectivesIn(content))
      ?directive.uri.stringValue,
  };

  /// The URIs of [content]'s imports and exports starting on one of
  /// [lines], 1-based.
  static Set<String> _urisOnLines(String content, Set<int> lines) {
    if (lines.isEmpty) return const {};
    final unit = parseDart(content).unit;
    return {
      for (final directive in unit.directives.whereType<NamespaceDirective>())
        if (lines.contains(
          unit.lineInfo.getLocation(directive.offset).lineNumber,
        ))
          ?directive.uri.stringValue,
    };
  }

  /// The imports and exports of [content].
  static Iterable<NamespaceDirective> _namespaceDirectivesIn(String content) =>
      parseDart(content).unit.directives.whereType<NamespaceDirective>();

  /// The URI with the most votes of [counts]; null on a tie.
  static String? _winnerOf(Map<String, int> counts) {
    final ranked = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    if (ranked.length > 1 && ranked[0].value == ranked[1].value) return null;
    return ranked.first.key;
  }
}
