import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/code_declaration.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/search_result.dart';
import 'package:fide/models/source_declaration.dart';
import 'package:fide/models/text_truncation.dart';
import 'package:fide/services/agent_reports.dart';
import 'package:fide/services/code_declarations.dart';
import 'package:fide/services/declaration_finder.dart';
import 'package:fide/services/project_file_store.dart';
import 'package:path/path.dart' as p;

/// Finds the uses of the declaration at a 1-based line and column of a
/// file, by path relative to the project root, through the project's
/// resolved analysis (`CodeNavigator.find`), so `add` finds the calls of
/// that `add` alone.
typedef UsesFinder = Future<List<SearchResult>> Function(
  String filePath,
  int line,
  int column,
);

/// Tells the AI agent where the project uses a declaration it names, each
/// use with the declaration holding it: what a model can't tell from
/// `search`, which matches text, nor from `find_declaration`, which only
/// says where a name is declared. Asked "what breaks if I change Cart?",
/// a model otherwise searches the name again and again.
class DeclarationUses {
  /// Creates the finder of uses reading the project through [_files] and
  /// resolving them with [_uses].
  const DeclarationUses(this._files, this._uses);

  /// The project's files.
  final ProjectFileStore _files;

  /// Resolves the uses of a declaration.
  final UsesFinder _uses;

  /// The uses of [written], a name or `Type.member`, one per line as
  /// `path:line (in Type.member): code`, at most
  /// [AppMetric.aiReferencesListed] of them, headed by where it is
  /// declared and how many uses in how many files; when several
  /// declarations bear the name, or none, what [DeclarationFinder.single]
  /// says of it.
  Future<String> describe(String written) async {
    final SourceDeclaration found;
    try {
      found = await DeclarationFinder(_files).single(written);
    } on UnresolvedNameException catch (e) {
      // Nothing to list is an answer, not a failed call
      return e.message;
    }
    final SourceDeclaration(:path, :declaration) = found;
    final uses = await _uses(
      path,
      declaration.start.line,
      declaration.start.column,
    );
    final place = '${declaration.qualifiedName} ($path:${declaration.line})';
    if (uses.isEmpty) return '$place is used nowhere in the project.';
    final files = {for (final use in uses) use.location.path};
    final listed = uses.take(AppMetric.aiReferencesListed).toList();
    final holders = await _holdersOf(listed);
    return [
      '$place has ${uses.length.count(AppStrings.useNoun)} in '
          '${files.length.count(AppStrings.fileNoun)}:',
      for (final use in listed) _lineOf(use, holders[use]),
      ?AgentReports.moreThan(uses.length, listed: listed.length),
    ].join('\n');
  }

  /// The declaration holding each of [uses], the innermost, by use; none
  /// for a use outside every declaration, such as in an import.
  Future<Map<SearchResult, CodeDeclaration>> _holdersOf(
    List<SearchResult> uses,
  ) async {
    final holders = <SearchResult, CodeDeclaration>{};
    final byFile = <String, List<CodeDeclaration>>{};
    for (final use in uses) {
      final path = use.location.path;
      final declarations = byFile[path] ??= CodeDeclarations.of(
        await _files.read(path),
      );
      final holder = CodeDeclarations.innermostAt(
        declarations,
        use.location.line,
      );
      if (holder != null) holders[use] = holder;
    }
    return holders;
  }

  /// The line telling [use], held by [holder] when it has one.
  String _lineOf(SearchResult use, CodeDeclaration? holder) {
    final path = p.relative(use.location.path, from: _files.root);
    final within = holder == null ? '' : ' (in ${holder.qualifiedName})';
    return '$path:${use.location.line}$within: '
        '${use.lineContent.trim().truncated(AppMetric.aiSearchLineChars)}';
  }
}
