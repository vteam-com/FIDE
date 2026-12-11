import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/scope.dart';
import 'package:fide/constants/code_taxonomy.dart';
import 'package:fide/models/dart_imports.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/source_fix.dart';
import 'package:path/path.dart' as p;

/// What every fix extracting code into a new widget of its own file
/// shares, so they write it alike: Repeated Widget Settings' Extract
/// Widget, into the widgets folder, and Dialogs in Views' Extract Dialog,
/// into the dialogs folder.
///
/// The new widget is a `StatelessWidget` named by the user: its code
/// says [SourceFix.widgetName] and its file [SourceFix.widgetFile] until
/// [SourceFix.named] fills them in. The name proposed is made unique with
/// `uniqueName`.
abstract final class WidgetExtraction {
  /// The framework classes the new widget's code names
  /// ([CodeTaxonomy.extractedWidgetNames]) as [scope], the scope of the
  /// code the widget is extracted from, sees them: null for each it
  /// doesn't, as when the file doesn't import Flutter's widgets.
  static List<Element?> frameworkIn(Scope scope) => [
    for (final name in CodeTaxonomy.extractedWidgetNames)
      scope.lookup(name).getter,
  ];

  /// The project-relative path of the new widget's file in [folder], such
  /// as `lib/widgets`, with `/` separators.
  static String pathIn(String folder) =>
      p.posix.join(folder, '${SourceFix.widgetFile}.dart');

  /// The `package:` URI importing the new widget's file in [folder] of
  /// the package [packageName].
  static String importUriIn(String packageName, String folder) => packageUriOf(
    packageName,
    p.posix.relative(pathIn(folder), from: ProjectPaths.libFolder),
  );
}
