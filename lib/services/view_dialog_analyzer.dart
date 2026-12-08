import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/view_dialog_review.dart';
import 'package:fide/services/file_layout_analyzer.dart';
import 'package:fide/services/parsed_source_file.dart';
import 'package:fide/services/widget_creation.dart';

part 'view_dialog_analyzer.dialog_finder.dart';

/// Finds the dialogs a Flutter project's views build themselves, reading
/// its Dart code without resolving it, as fCheck's analyzers do: each
/// call opening a dialog (`showDialog` and its kin) in a view whose
/// builder returns a widget no file outside the views declares, such as
/// an inline `AlertDialog`, or one code can't tell.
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

  /// The functions opening a dialog.
  static const Set<String> showFunctions = {
    'showAdaptiveDialog',
    'showCupertinoDialog',
    'showDialog',
    'showGeneralDialog',
  };

  /// The arguments building the dialog's widget.
  static const Set<String> builderArguments = {'builder', 'pageBuilder'};

  /// Reviews the views of the project at [projectPath]; synchronous, so
  /// run it off the UI thread.
  ViewDialogReview analyze(String projectPath) {
    final paths = ProjectPaths(projectPath);
    final views = const FileLayoutAnalyzer().viewsOf(projectPath);
    final files = ParsedSourceFile.readAll(
      paths.libDir,
      ignoreName: ignoreName,
    );
    // A dialog widget declared outside the views is already apart
    final apart = {
      for (final file in files)
        if (!views.contains(paths.relativeOf(file.path)))
          for (final declaration
              in file.unit.declarations.whereType<ClassDeclaration>())
            declaration.namePart.typeName.lexeme,
    };
    final dialogs = <ViewDialog>[];
    var viewCount = 0;
    for (final file in files) {
      final relative = paths.relativeOf(file.path);
      if (!views.contains(relative) || file.isIgnored) continue;
      viewCount++;
      final finder = _DialogFinder(file, relative, apart);
      file.unit.accept(finder);
      dialogs.addAll(finder.dialogs);
    }
    return ViewDialogReview(dialogs: dialogs, viewCount: viewCount);
  }
}
