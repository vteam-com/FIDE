import 'dart:io';
import 'dart:isolate';

import 'package:analyzer/dart/analysis/analysis_context.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/code_taxonomy.dart';
import 'package:fide/models/class_split_result.dart';
import 'package:fide/models/dart_imports.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/models/import_graph.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/project_name.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/text_edit.dart';
import 'package:fide/models/text_offsets.dart';
import 'package:fide/models/unique_name.dart';
import 'package:fide/services/compile_errors.dart';
import 'package:fide/services/dart_references.dart';
import 'package:fide/services/file_type_utils.dart';
import 'package:fide/services/import_scope.dart';
import 'package:fide/services/name_locator.dart';
import 'package:fide/services/name_uses.dart';
import 'package:fide/services/parsed_source_file.dart';
import 'package:fide/services/widget_states.dart';
import 'package:path/path.dart' as p;

part 'class_splitter.class_mover.dart';
part 'class_splitter.class_split_exception.dart';
part 'class_splitter.dependent_updater.dart';
part 'class_splitter.group_move.dart';
part 'class_splitter.method_finder.dart';
part 'class_splitter.planner.dart';
part 'class_splitter.privatizer.dart';
part 'class_splitter.pure_methods.dart';
part 'class_splitter.source_ranges.dart';
part 'class_splitter.split_plan.dart';
part 'class_splitter.state_gatherer.dart';
part 'class_splitter.state_test_cleaning.dart';
part 'class_splitter.test_cleaner.dart';

/// Deterministic "one public class per file" refactoring for Dart sources.
///
/// A widget's `State` is part of its widget, not a class of its own: one
/// in a part file moves beside its widget, a public one no other library
/// uses becomes private (`_FooState`), and one another library uses,
/// through a `GlobalKey<FooState>`, stays public by its widget; one whose
/// line ends with `// ignore: fcheck_widget_state` is left as it is. Every other public class but one leaves the file for
/// `<class_name>.dart` next to it, importing only what it uses; the
/// original file and every library using the class through it get their
/// imports updated. Private declarations only that class uses go with it,
/// a stateful widget's private `State` too. A class tangled with
/// private declarations the rest of the library also uses can't leave the
/// library, so it moves to a `part` file (`<file>.<class_name>.dart`)
/// instead.
///
/// The analysis is resolved against the project's packages, and a plan that
/// would add compile errors, or a Layers issue fCheck would report, is
/// rejected. A class and the file it leaves that would import each other
/// share one library instead: the class moves to a part file.
class ClassSplitter {
  /// Creates a splitter resolving code against the Dart SDK at
  /// [dartSdkPath], reading the project's files through [readFile].
  const ClassSplitter({
    required this.dartSdkPath,
    this.readFile = _readFromDisk,
  });

  /// Root of the Dart SDK (the folder holding `lib/core`).
  final String dartSdkPath;

  /// Reads the text of the file at a path, by default from disk; the plan
  /// reads each file at most once. Runs in the background isolate.
  final String Function(String path) readFile;

  /// Plans the split of [filePath], analyzing [projectPath] in a background
  /// isolate, or, when [statesOnly], only the tidying of its widgets'
  /// `State`s: each moved beside its widget and made private; throws a
  /// [ClassSplitException] when it can't be done safely.
  Future<ClassSplitResult> plan({
    required String projectPath,
    required String filePath,
    bool statesOnly = false,
  }) {
    final sdkPath = dartSdkPath;
    final read = readFile;
    return Isolate.run(
      () => _Planner(
        sdkPath: sdkPath,
        projectPath: projectPath,
        filePath: filePath,
        readFile: read,
        statesOnly: statesOnly,
      ).run(),
    );
  }

  /// [path]'s text, read from disk.
  static String _readFromDisk(String path) => File(path).readAsStringSync();
}

/// Adds to [removals], by path, the removal of the lines of [directive], an
/// import of [unit] nothing there uses any more.
void _removeImport(
  NamespaceDirective directive,
  ResolvedUnitResult unit,
  Map<String, List<TextEdit>> removals,
) => (removals[unit.path] ??= []).add(
  TextEdit.wholeLines(unit.content, directive.offset, directive.end),
);
