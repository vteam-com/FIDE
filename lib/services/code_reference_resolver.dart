import 'package:fide/models/code_references.dart';
import 'package:fide/models/code_span.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/services/declaration_finder.dart';
import 'package:fide/services/project_file_store.dart';

/// Tells which places of the project an AI reply's code spans name: a
/// project file, `lib/main.dart`, at a line when given (`lib/main.dart:12`,
/// or "at line 12" after it), or a name the project declares in one file
/// alone, `CartScreen`, `Cart.add` or `add()`.
class CodeReferenceResolver {
  /// Creates a resolver reading the project through [_files].
  CodeReferenceResolver(this._files);

  /// A file path with an extension, then a line, or a line range, when
  /// given.
  static final RegExp _pathLine = RegExp(
    r'^(?<path>[\w./\-]+\.\w+)(?::(?<line>\d+)(?:[-:]\d+)?)?$',
  );

  /// A Dart name, or a type's then a member's.
  static final RegExp _name = RegExp(
    r'^[A-Za-z_$][\w$]*(?:\.[A-Za-z_$][\w$]*)?$',
  );

  /// The line a reply names after a path, as in "`lib/a.dart` at line 12".
  static final RegExp _lineAfter = RegExp(
    r'^,?\s+(?:at |on )?line (\d+)',
    caseSensitive: false,
  );

  /// What a call adds after a name, as in `add()`.
  static const String _callSuffix = '()';

  /// The project's files.
  final ProjectFileStore _files;

  /// Finds the declarations a name names.
  late final DeclarationFinder _declarations = DeclarationFinder(_files);

  /// The places the code spans of [markdown] name, each span text once.
  Future<CodeReferences> resolve(String markdown) async {
    final places = <String, SourceLocation>{};
    final tried = <String>{};
    for (final span in CodeReferences.spansIn(markdown)) {
      if (!tried.add(span.text)) continue;
      if (await _placeOf(span, markdown) case final place?) {
        places[span.text] = place;
      }
    }
    return CodeReferences(places);
  }

  /// The project file [text] names, at the line it names or [after] it
  /// names, else at its start; null when [text] names no project file,
  /// such as `Cart.add`, which reads as a path too.
  Future<SourceLocation?> _fileAt(String text, String after) async {
    final match = _pathLine.firstMatch(text);
    if (match == null) return null;
    final path = match.namedGroup('path')!;
    if (!await _files.exists(path)) return null;
    final line =
        int.tryParse(match.namedGroup('line') ?? '') ??
        int.tryParse(_lineAfter.firstMatch(after)?.group(1) ?? '') ??
        1;
    return SourceLocation(_files.resolve(path), line);
  }

  /// The place [span] of [markdown] names; null when it names none, or a
  /// name several files declare, such as `build`.
  Future<SourceLocation?> _placeOf(CodeSpan span, String markdown) async {
    final text = span.text.trim();
    if (await _fileAt(text, markdown.substring(span.end)) case final place?) {
      return place;
    }
    final name = text.endsWith(_callSuffix)
        ? text.substring(0, text.length - _callSuffix.length)
        : text;
    if (!_name.hasMatch(name)) return null;
    final found = await _declarations.find(name);
    if (found.isEmpty || found.any((each) => each.path != found.first.path)) {
      return null;
    }
    return SourceLocation(
      _files.resolve(found.first.path),
      found.first.declaration.line,
    );
  }
}
