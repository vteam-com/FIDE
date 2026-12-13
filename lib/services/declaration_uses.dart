import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/code_declaration.dart';
import 'package:fide/models/code_declaration_kind.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/search_result.dart';
import 'package:fide/models/source_declaration.dart';
import 'package:fide/models/text_truncation.dart';
import 'package:fide/services/code_declarations.dart';
import 'package:fide/services/declaration_finder.dart';
import 'package:fide/services/project_file_store.dart';
import 'package:path/path.dart' as p;

/// Finds the uses of the declaration of a name, the line and column
/// given, through the project's resolved analysis (`CodeNavigator.find`),
/// so `add` finds the calls of that `add` alone.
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
  /// declarations bear the name, their qualified names instead, so the
  /// model asks again for one.
  ///
  /// Throws a [FormatException] when it names only constructors, whose
  /// uses are the type's.
  Future<String> describe(String written) async {
    final name = written.trim();
    final declared = await DeclarationFinder(_files).find(name);
    // A constructor named as its type is found with it: the type's uses
    // hold its calls
    final found = [
      for (final entry in declared)
        if (entry.declaration.kind != CodeDeclarationKind.constructor) entry,
    ];
    if (found.isEmpty) {
      if (declared.isNotEmpty) {
        throw FormatException(
          '$name is a constructor: ask for the uses of its type.',
        );
      }
      return 'No declaration of $name in the project\'s Dart code: it may '
          'come from a package or the SDK, or be spelled otherwise.';
    }
    if (found.length > 1) return _ambiguous(name, found);
    final SourceDeclaration(:path, :declaration) = found.single;
    final uses = await _uses(
      _files.resolve(path),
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
      if (uses.length > listed.length)
        '… and ${uses.length - listed.length} more.',
    ].join('\n');
  }

  /// The reply when [found], the declarations of [name], are several.
  static String _ambiguous(String name, List<SourceDeclaration> found) => [
    '$name is declared ${found.length} times; call again with one of:',
    for (final SourceDeclaration(:path, :declaration) in found.take(
      AppMetric.aiDeclarationsListed,
    ))
      '${declaration.qualifiedName} ($path:${declaration.line})',
    if (found.length > AppMetric.aiDeclarationsListed)
      '… and ${found.length - AppMetric.aiDeclarationsListed} more.',
  ].join('\n');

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
      final line = use.location.line;
      CodeDeclaration? innermost;
      for (final declaration in declarations) {
        if (declaration.line <= line &&
            line <= declaration.endLine &&
            (innermost == null ||
                declaration.lineCount < innermost.lineCount)) {
          innermost = declaration;
        }
      }
      if (innermost != null) holders[use] = innermost;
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
