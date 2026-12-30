import 'dart:isolate';

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/compile_error.dart';
import 'package:fide/models/dart_imports.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/models/error_fix.dart';
import 'package:fide/models/fix_stage.dart';
import 'package:fide/models/name_spelling.dart';
import 'package:fide/models/offered_fix.dart';
import 'package:fide/services/chat_model.dart';
import 'package:fide/services/compile_error_source.dart';
import 'package:fide/services/error_fix_finder.dart';
import 'package:fide/services/import_habits.dart';
import 'package:fide/services/project_config_reader.dart';

/// An import the server offers: its [uri], its [prefix], if any, and the
/// file at [path] it goes in.
typedef _OfferedImport = ({String uri, String? prefix, String path});

/// Picks, among the fixes the Dart language server offers for each error,
/// the one with no plausible other. It offers several as a rule, the wrong
/// one often first: for `p.join` without the import of `path`, it can
/// offer to call the variable `t` instead; for a value that may be null, a
/// `!` crashing the app later. So only the kinds with a single answer are
/// taken ([_sureKinds]), a name only for a slip of the keyboard
/// ([NameSpelling]) and, of several libraries, the one the project itself
/// uses ([ImportHabits]).
class ServerFixFinder implements ErrorFixFinder {
  /// Creates the finder of the project at [_projectPath], whose fixes
  /// [_source] offers.
  ServerFixFinder(this._source, this._projectPath);

  /// The kinds of fix with no plausible other, and when each is made.
  /// Never one making code compile without making it right: a `!`, a cast,
  /// a stub of a missing method or an argument made up.
  static const Map<String, FixStage> _sureKinds = {
    'insertSemicolon': FixStage.syntax,
    'add.async': FixStage.names,
    'add.await': FixStage.names,
    'change.toStaticAccess': FixStage.names,
    'dataDriven': FixStage.names,
    'makeVariableNotFinal': FixStage.names,
    'remove.const': FixStage.names,
    'remove.parenthesisInGetterInvocation': FixStage.names,
  };

  /// The error of code that doesn't parse for want of a `;` or a bracket.
  static const String _unreadCode = 'expected_token';

  /// The kinds of fix writing another name, right for a slip alone.
  static const Set<String> _spellingKinds = {
    'change.argumentName',
    'change.to',
  };

  /// The kinds of fix reaching a library the file already imports: adding
  /// a name to its `show`, or its prefix to the name.
  static const Set<String> _importedKinds = {
    'import.libraryCombinator',
    'import.libraryPrefix',
  };

  /// What the kind of every other fix importing a library starts with.
  static const List<String> _importKinds = [
    'import.libraryProject',
    'import.librarySdk',
  ];

  /// What the kind of a fix importing one name of a library ends with, its
  /// twin importing it whole.
  static const String _showKind = 'Show';

  final String _projectPath;

  final CompileErrorSource _source;

  /// How the project imports the names asked about so far.
  ImportHabits? _habits;

  /// The errors on a name found no fix for, wherever they are.
  final Set<(String code, String message)> _unanswered = {};

  @override
  Future<List<ErrorFix>> fixesOf(
    List<CompileError> errors, {
    AiCancelToken? cancel,
  }) async {
    // Code that doesn't parse alone first: the other errors may come of it
    final unread = await _fixesAmong([
      for (final error in errors)
        if (error.code == _unreadCode) error,
    ], cancel);
    return unread.isNotEmpty ? unread : _fixesAmong(errors, cancel);
  }

  /// The fixes of [errors], enough of them to be made together, a name with
  /// none in one file not asked about in the others: asked about each use,
  /// a class deleted took minutes.
  Future<List<ErrorFix>> _fixesAmong(
    List<CompileError> errors,
    AiCancelToken? cancel,
  ) async {
    final fixes = <ErrorFix>[];
    for (final error in errors) {
      if (fixes.length == AppMetric.compileErrorsFixedAtOnce) break;
      final problem = (error.code, error.message);
      if (_unanswered.contains(problem) || _comesOfOthers(error, errors)) {
        continue;
      }
      cancel?.throwIfCancelled();
      if (await _fixOf(error, errors) case final fix?) {
        fixes.add(fix);
      } else if (error.message.contains("'${error.subject}'")) {
        _unanswered.add(problem);
      }
    }
    return fixes;
  }

  /// Whether [error] tells that code isn't constant while its file has
  /// [errors] of another kind: a name nothing declares is no constant
  /// either, and dropping the `const` would hide that, not fix it.
  static bool _comesOfOthers(CompileError error, List<CompileError> errors) =>
      _isOnConstant(error) &&
      errors.any((other) => other.path == error.path && !_isOnConstant(other));

  /// Whether [error] is one of a constant, by its name.
  static bool _isOnConstant(CompileError error) =>
      error.code.contains(Keyword.CONST.lexeme);

  /// The fix of [error], one of [errors], when one alone is right.
  Future<ErrorFix?> _fixOf(
    CompileError error,
    List<CompileError> errors,
  ) async {
    final offered = await _source.fixesOf(error);
    if (_importedOf(error, offered) case final fix?) return fix;
    final libraries = _librariesIn(
      offered,
      await const ProjectConfigReader().packageName(_projectPath),
    );
    if (libraries.isEmpty) return _sureOf(error, offered);
    final library = libraries.length == 1
        ? libraries.keys.single
        : (await _habitsAbout({for (final error in errors) error.subject}))
              .usual(libraries.keys, error.subject);
    return library == null ? null : _importing(error, libraries[library]!);
  }

  /// How the project imports [names], read again only for new ones.
  Future<ImportHabits> _habitsAbout(Set<String> names) async {
    final known = _habits;
    if (known != null && known.names.containsAll(names)) return known;
    return _habits = await _readHabits(_projectPath, {
      ...?known?.names,
      ...names,
    });
  }

  /// The habits of the project at [root] about [names], read on another
  /// isolate; static, so it is sent nothing of the finder.
  static Future<ImportHabits> _readHabits(String root, Set<String> names) =>
      Isolate.run(() => ImportHabits.readSync(root, names));

  /// The libraries [offered] imports, the first form of each kept, as the
  /// server ranks a relative URI and a `package:` one by the project's
  /// lints; [package] is the project's name.
  Map<ImportedLibrary, _OfferedImport> _librariesIn(
    List<OfferedFix> offered,
    String? package,
  ) {
    final libraries = <ImportedLibrary, _OfferedImport>{};
    for (final fix in offered) {
      if (!_importKinds.any(fix.kind.startsWith) ||
          fix.kind.endsWith(_showKind)) {
        continue;
      }
      for (final MapEntry(key: path, value: edits) in fix.edits.entries) {
        for (final import in parseDart(
          edits.map((edit) => edit.replacement).join(),
        ).unit.directives.whereType<ImportDirective>()) {
          final uri = import.uri.stringValue;
          if (uri == null) continue;
          final prefix = import.prefix?.name;
          final library = ImportHabits.libraryOf(
            uri,
            from: path,
            projectPath: _projectPath,
            packageName: package,
          );
          libraries.putIfAbsent((
            library: library,
            prefix: prefix,
          ), () => (uri: uri, prefix: prefix, path: path));
        }
      }
    }
    return libraries;
  }

  /// The fix of [error] making [import].
  static ErrorFix _importing(CompileError error, _OfferedImport import) {
    final directive = importDirective(import.uri, prefix: import.prefix);
    return ErrorFix(
      error,
      stage: FixStage.imports,
      title: QualityStrings.addedDirective(directive),
      imports: {import.path: directive},
    );
  }

  /// The fix of [error] among [offered] reaching a library its file
  /// already imports; null when none does.
  static ErrorFix? _importedOf(CompileError error, List<OfferedFix> offered) {
    final fix = offered
        .where((fix) => _importedKinds.contains(fix.kind))
        .firstOrNull;
    return fix == null ? null : _making(error, fix, FixStage.imports);
  }

  /// The one fix of [error] among [offered] that is right whatever the
  /// code means; null when there is none, or several.
  static ErrorFix? _sureOf(CompileError error, List<OfferedFix> offered) {
    final sure = [
      for (final fix in offered)
        if (_sureKinds.containsKey(fix.kind) || _isSlip(error, fix)) fix,
    ];
    return sure.length == 1
        ? _making(error, sure.single, _stageOf(sure.single))
        : null;
  }

  /// When [fix] is made.
  static FixStage _stageOf(OfferedFix fix) =>
      _sureKinds[fix.kind] ?? FixStage.names;

  /// Whether [fix] writes the name [error] is on without the slip in it.
  static bool _isSlip(CompileError error, OfferedFix fix) =>
      _spellingKinds.contains(fix.kind) &&
      switch (fix.edits.values.expand((edits) => edits).toList()) {
        [final edit] => NameSpelling.isSlipOf(error.subject, edit.replacement),
        _ => false,
      };

  /// The fix of [error] made as [fix] offers, in [stage].
  static ErrorFix _making(CompileError error, OfferedFix fix, FixStage stage) =>
      ErrorFix(error, stage: stage, title: fix.title, edits: fix.edits);
}
