import 'dart:isolate';

import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/code_taxonomy.dart';
import 'package:fide/models/code_category.dart';
import 'package:fide/models/dart_imports.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/models/import_graph.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/source_fix.dart';
import 'package:fide/models/stateless_widget_code.dart';
import 'package:fide/models/text_edit.dart';
import 'package:fide/models/unique_name.dart';
import 'package:fide/models/view_dialog_review.dart';
import 'package:fide/services/dart_references.dart';
import 'package:fide/services/file_layout_analyzer.dart';
import 'package:fide/services/import_scope.dart';
import 'package:fide/services/parsed_source_file.dart';
import 'package:fide/services/project_config_reader.dart';
import 'package:fide/services/widget_creation.dart';
import 'package:fide/services/widget_extraction.dart';
import 'package:fide/services/widget_states.dart';
import 'package:path/path.dart' as p;

part 'view_dialog_analyzer.capture.dart';
part 'view_dialog_analyzer.dialog_call.dart';
part 'view_dialog_analyzer.dialog_capture.dart';
part 'view_dialog_analyzer.dialog_extraction.dart';
part 'view_dialog_analyzer.dialog_finder.dart';
part 'view_dialog_analyzer.dialog_widget_code.dart';

/// Finds the dialogs a Flutter project's views build themselves: each
/// call opening a dialog (`showDialog` and its kin) in a view whose
/// builder returns a widget no file outside the views declares, such as
/// an inline `AlertDialog`, or one code can't tell; each with Extract
/// Dialog, moving the dialog into its own widget in the dialogs folder,
/// or why code can't.
///
/// Views are told as the File Layout review tells them
/// ([FileLayoutAnalyzer.viewsOf]), never by folder. A call on a line
/// ending with `// ignore: fcheck_view_dialog`, or in a file whose
/// leading comments say so, is left alone.
///
/// Evaluation: FIDE finds these itself for now; once they prove useful,
/// the analysis moves into fCheck.
class ViewDialogAnalyzer {
  /// Creates a stateless analyzer.
  const ViewDialogAnalyzer();

  /// The name an `// ignore:` comment gives to skip the analyzer, in
  /// fCheck's naming.
  static const String ignoreName = 'fcheck_view_dialog';

  /// The arguments building the dialog's widget.
  static const Set<String> builderArguments = {'builder', 'pageBuilder'};

  /// Reviews the views of the project at [projectPath], resolved against
  /// the Dart SDK at [sdkPath], off the UI thread.
  Future<ViewDialogReview> review(String projectPath, String sdkPath) =>
      Isolate.run(() => _review(projectPath, sdkPath));

  /// [review]'s work, on the background isolate: finds the views, then
  /// resolves each view's library and plans Extract Dialog for each
  /// dialog it builds.
  static Future<ViewDialogReview> _review(
    String projectPath,
    String sdkPath,
  ) async {
    final paths = ProjectPaths(projectPath);
    final packageName = ProjectConfigReader.packageNameIn(projectPath);
    final parsed = ParsedSourceFile.readAll(
      paths.libDir,
      ignoreName: ignoreName,
    );
    final views = const FileLayoutAnalyzer().viewsOf(
      projectPath,
      files: parsed,
    );
    final files = {for (final file in parsed) file.path: file};
    final declared = <String>{};
    // A dialog widget declared outside the views is already apart
    final apart = <String>{};
    for (final file in files.values) {
      for (final declaration in file.unit.declarations) {
        final names = _namesOf(declaration);
        declared.addAll(names);
        if (declaration is ClassDeclaration &&
            !views.contains(paths.relativeOf(file.path))) {
          apart.addAll(names);
        }
      }
    }
    final libraries = [
      for (final file in files.values)
        if (views.contains(paths.relativeOf(file.path)) &&
            !isPartFile(file.unit))
          file.path,
    ];
    final collection = AnalysisContextCollection(
      includedPaths: [paths.libDir],
      sdkPath: sdkPath,
    );
    final finders = <_DialogFinder>[];
    final taken = {...declared};
    for (final path in libraries) {
      final session = collection.contextFor(path).currentSession;
      final library = await session.getResolvedLibrary(path);
      if (library is! ResolvedLibraryResult) continue;
      for (final unit in library.units) {
        final file = files[unit.path];
        if (file == null || file.isIgnored) continue;
        final finder = _DialogFinder(
          library,
          unit,
          file,
          relativePath: paths.relativeOf(unit.path),
          projectPath: projectPath,
          packageName: packageName,
          apart: apart,
        );
        unit.unit.accept(finder);
        finders.add(finder);
        // The names the view sees, which its new import can't shadow
        for (final import in unit.libraryFragment.libraryImports) {
          taken.addAll(import.namespace.definedNames2.keys);
        }
      }
    }
    return ViewDialogReview(
      dialogs: [
        for (final finder in finders)
          for (final call in finder.calls) call.reviewed(taken),
      ],
      viewCount: finders.length,
      takenNames: taken,
      packageName: packageName,
      graph: ImportGraph({
        for (final file in files.values)
          paths.relativeOf(file.path): ImportGraph.dependenciesIn(
            paths.relativeOf(file.path),
            file.unit,
            packageName: packageName,
          ),
      }),
    );
  }

  /// The names [declaration] declares at the top level.
  static Iterable<String> _namesOf(CompilationUnitMember declaration) =>
      switch (declaration) {
        ClassDeclaration(:final namePart) => [namePart.typeName.lexeme],
        EnumDeclaration(:final namePart) => [namePart.typeName.lexeme],
        ExtensionTypeDeclaration(:final namePart) => [namePart.typeName.lexeme],
        MixinDeclaration(:final name) => [name.lexeme],
        FunctionDeclaration(:final name) => [name.lexeme],
        TypeAlias(:final name) => [name.lexeme],
        TopLevelVariableDeclaration(:final variables) => [
          for (final variable in variables.variables) variable.name.lexeme,
        ],
        _ => const [],
      };
}
