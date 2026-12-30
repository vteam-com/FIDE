import 'dart:io';

import 'package:fide/models/compile_error.dart';
import 'package:fide/models/dart_imports.dart';
import 'package:fide/models/offered_fix.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/models/text_edit.dart';
import 'package:fide/services/compile_error_source.dart';

/// A word [FakeCompileErrors] tells as an error named [code], until its
/// file holds [clearedBy]: what the server offers for it, by [offers].
class FakeError {
  /// Creates the error.
  const FakeError(this.code, {this.offers = _none, this.clearedBy});

  /// A name nothing declares, fixed by writing [name] instead; by nothing
  /// without one.
  FakeError.undefined([String? name])
    : this(
        'undefined_identifier',
        offers: (error) => [
          if (name != null)
            FakeCompileErrors.replacing(error, name, kind: 'change.to'),
        ],
      );

  /// The error's name.
  final String code;

  /// The fixes offered for the error where it is.
  final List<OfferedFix> Function(CompileError error) offers;

  /// The code clearing it; null when only the word gone does.
  final String? clearedBy;

  static List<OfferedFix> _none(CompileError _) => const [];
}

/// An analysis telling as errors the words of the project's files that
/// [wrong] names, each with its code and the fixes offered for it.
class FakeCompileErrors implements CompileErrorSource {
  /// Creates the analysis of the files at [paths].
  FakeCompileErrors(this.paths, this.wrong);

  /// The absolute paths of the files read, in the order of their errors.
  final List<String> paths;

  /// The error of each wrong word.
  final Map<String, FakeError> wrong;

  /// The errors asked about, by file name and word.
  final List<String> asked = [];

  /// Whether the analysis was ended.
  bool isDisposed = false;

  /// The offer of [kind] to write [code] instead.
  static OfferedFix replacing(
    CompileError error,
    String code, {
    required String kind,
  }) => OfferedFix(
    kind: kind,
    title: "Change to '$code'",
    edits: {
      error.path: [TextEdit(error.offset, error.subject.length, code)],
    },
  );

  /// The offer to import the library [uri].
  static OfferedFix importing(CompileError error, String uri) => OfferedFix(
    kind: 'import.libraryProject1',
    title: "Import library '$uri'",
    edits: {
      error.path: [TextEdit(0, 0, '${importDirective(uri)}\n')],
    },
  );

  @override
  Future<List<CompileError>?> errors({Future<void>? stop}) async => [
    for (final path in paths)
      for (final MapEntry(key: word, value: error) in wrong.entries)
        if (File(path).readAsStringSync() case final content
            when content.contains(word) &&
                !content.contains(error.clearedBy ?? '\u0000'))
          CompileError(
            location: SourceLocation(path, 1),
            offset: content.indexOf(word),
            subject: word,
            code: error.code,
            message: "Undefined name '$word'.",
          ),
  ];

  @override
  Future<List<OfferedFix>> fixesOf(CompileError error) async {
    asked.add(
      '${error.path.split(Platform.pathSeparator).last} ${error.subject}',
    );
    return wrong[error.subject]!.offers(error);
  }

  @override
  void didWrite(Iterable<String> paths) {}

  @override
  void dispose() => isDisposed = true;
}
