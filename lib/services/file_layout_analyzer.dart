import 'dart:io';

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/code_taxonomy.dart';
import 'package:fide/models/code_category.dart';
import 'package:fide/models/dart_imports.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/models/declared_class.dart';
import 'package:fide/models/file_layout_review.dart';
import 'package:fide/models/grouping.dart';
import 'package:fide/models/import_graph.dart';
import 'package:fide/models/project_name.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/services/creation_visitor.dart';
import 'package:fide/services/parsed_source_file.dart';
import 'package:fide/services/project_config_reader.dart';
import 'package:fide/services/widget_creation.dart';
import 'package:fide/services/widget_kinds.dart';
import 'package:path/path.dart' as p;

part 'file_layout_analyzer.creations.dart';
part 'file_layout_analyzer.file_traits.dart';
part 'file_layout_analyzer.kinds.dart';
part 'file_layout_analyzer.library.dart';
part 'file_layout_analyzer.move_planner.dart';

/// What a placement rule of [FileLayoutAnalyzer] reads of a library: the
/// library, the project's kinds, whether it reads state or is plain Dart,
/// and its public types, classes and widgets.
typedef _PlacedFile = ({
  _Library library,
  _Kinds kinds,
  bool readsState,
  bool isPlainDart,
  List<CompilationUnitMember> types,
  List<ClassDeclaration> classes,
  List<ClassDeclaration> widgets,
});

/// A kind [FileLayoutAnalyzer] places files in, and the declarations of a
/// file making it that kind: none when it isn't.
typedef _Placement = ({
  CodeCategory category,
  List<CompilationUnitMember> Function(_PlacedFile file) declarations,
});

/// Finds the files of a Flutter project's `lib` folder outside the folder
/// their kind belongs in, reading its Dart code without resolving it, as
/// fCheck's analyzers do:
///
/// - a view, a screen or page: a widget building a `Scaffold`, itself or
///   through a project widget wrapping one around the widget it takes,
///   or one the app opens as a route, belongs in `lib/views`;
/// - a pure widget: a file declaring only widgets and their states that
///   reads no app state, importing no state management package, nor
///   through the project files it imports, belongs in `lib/widgets`;
/// - a model: a file declaring plain Dart types (enums, classes holding
///   data) that imports only plain Dart libraries, itself and through the
///   project files it imports, without async code, belongs in
///   `lib/models`.
///
/// Widgets and their states are told apart by the classes they extend
/// ([WidgetKinds]), the names it knows of Flutter code read from
/// [CodeTaxonomy].
///
/// A file already in a folder named for its kind, at any depth (such as
/// a feature's own `widgets` folder), stays, as do the app's entry point,
/// the files building the app widget and the localizations. So does a
/// file whose leading comments say `// ignore: fcheck_file_layout`, or
/// whose main type starts on a line ending with it.
///
/// Evaluation: FIDE finds these itself for now; once they prove useful,
/// the analysis moves into fCheck.
class FileLayoutAnalyzer {
  /// Creates a stateless analyzer.
  const FileLayoutAnalyzer();

  /// The name an `// ignore:` comment gives to skip the analyzer, in
  /// fCheck's naming.
  static const String ignoreName = 'fcheck_file_layout';

  /// The kinds the review places a file in, each with the declarations
  /// that make a file that kind, in the order tried: the first kind with
  /// any takes the file.
  static const List<_Placement> _placements = [
    (category: CodeCategory.views, declarations: _screensIn),
    (category: CodeCategory.widgets, declarations: _widgetsIn),
    (category: CodeCategory.models, declarations: _modelsIn),
  ];

  /// Reviews the `lib` folder of the project at [projectPath]; synchronous,
  /// so run it off the UI thread.
  ///
  /// Reads the libraries, finds the files to move, then plans each move
  /// and Move All of each kind.
  FileLayoutReview analyze(String projectPath) {
    final packageName = ProjectConfigReader.packageNameIn(projectPath);
    final libraries = _librariesOf(
      projectPath,
      packageName,
      _readLib(projectPath),
    );
    final planner = _MovePlanner(projectPath);
    return planner.planned(
      FileLayoutReview(
        moves: planner.withBlockers(_movesOf(projectPath, libraries)),
        fileCount: libraries.length,
        packageName: packageName,
        graph: planner.graphOf(libraries, packageName),
        parts: planner.partsOf(libraries),
      ),
    );
  }

  /// The views of the `lib` folder of the project at [projectPath], by
  /// project-relative path with `/` separators: each file declaring a
  /// screen, private or public, wherever it is, or [_isNamedView], with
  /// its parts; ignored files too, as the comment only keeps a file where
  /// it is. Synchronous, so run it off the UI thread.
  ///
  /// Reads [files], the hand-written files of `lib` an analysis already
  /// parsed, whatever analyzer they were read for; reads `lib` when not
  /// given.
  Set<String> viewsOf(String projectPath, {List<ParsedSourceFile>? files}) {
    final libraries = _librariesOf(
      projectPath,
      ProjectConfigReader.packageNameIn(projectPath),
      files ?? _readLib(projectPath),
    );
    final kinds = _Kinds(libraries.values);
    return {
      for (final library in libraries.values)
        if (library.classes.any(kinds.isScreen) ||
            _isNamedView(library, kinds)) ...[
          library.relativePath,
          ...library.relativeParts,
        ],
    };
  }

  /// The hand-written files of the `lib` folder of the project at
  /// [projectPath], parsed.
  static List<ParsedSourceFile> _readLib(String projectPath) =>
      ParsedSourceFile.readAll(
        p.join(projectPath, ProjectPaths.libFolder),
        ignoreName: ignoreName,
      );

  /// The files of [libraries] to move: each library outside the folder
  /// of the kind it is, unless it is localizations or ignored.
  static List<FileMove> _movesOf(
    String projectPath,
    Map<String, _Library> libraries,
  ) {
    final kinds = _Kinds(libraries.values);
    final traits = _FileTraits(libraries, kinds);
    final skipped = [
      for (final directory in CodeCategory.localization.directories)
        p.join(projectPath, directory),
    ];
    return [
      for (final MapEntry(key: path, value: library) in libraries.entries)
        if (!skipped.any((folder) => p.isWithin(folder, path)))
          ?_moveOf(
            library,
            _placeOf(
              library,
              kinds,
              readsState: traits.readsState(path),
              isPlainDart: traits.isPlainDart(path),
            ),
          ),
    ];
  }

  /// The move of [library], placed as [placed] tells: none when it isn't
  /// placed, is in its kind's folder already, or is ignored.
  static FileMove? _moveOf(
    _Library library,
    ({CodeCategory category, CompilationUnitMember main})? placed,
  ) {
    if (placed == null) return null;
    final (:category, :main) = placed;
    final relative = library.relativePath;
    if (FileLayoutReview.isPlaced(category, relative)) return null;
    final file = library.file;
    final ownUnit = identical(main.root, file.unit);
    if (ownUnit ? file.isIgnoredAt(main) : file.isIgnored) return null;
    return FileMove(
      category: category,
      location: SourceLocation(relative, ownUnit ? file.lineOf(main) : 1),
      target: p.posix.join(
        FileLayoutReview.targetOf(category),
        p.posix.basename(relative),
      ),
      name: typeNameOf(main)!,
      parts: library.relativeParts,
    );
  }

  /// Whether [library] is a view by its name, which the review leaves in
  /// place: in a views folder, its file or one of its public widgets is
  /// named as a view (`accounts_view.dart`, `ViewAccounts`).
  static bool _isNamedView(_Library library, _Kinds kinds) =>
      FileLayoutReview.isPlaced(CodeCategory.views, library.relativePath) &&
      (CodeTaxonomy.viewFile.hasMatch(
            p.basenameWithoutExtension(library.file.path),
          ) ||
          library.publicTypes.whereType<ClassDeclaration>().any(
            (declaration) =>
                kinds.isWidget(declaration) &&
                CodeTaxonomy.isViewName(_Kinds.nameOf(declaration)),
          ));

  /// The libraries of [files], the parsed files of the `lib` folder of
  /// the project at [projectPath], whose `package:` imports start with
  /// [packageName], by absolute path, each read with its parts.
  static Map<String, _Library> _librariesOf(
    String projectPath,
    String? packageName,
    List<ParsedSourceFile> files,
  ) {
    final byPath = {for (final file in files) file.path: file};
    return {
      for (final file in files)
        if (!isPartFile(file.unit))
          file.path: _Library(
            file,
            files: byPath,
            projectPath: projectPath,
            packageName: packageName,
          ),
    };
  }

  /// The kind of [library] and its main type, the one the file is named
  /// after, else its first; null when its kind is none the review places:
  /// the app's entry point or widget, or a file mixing kinds.
  ///
  /// The first of [_placements] finding declarations in the file places
  /// it, [readsState] and [isPlainDart] telling what the file does.
  static ({CodeCategory category, CompilationUnitMember main})? _placeOf(
    _Library library,
    _Kinds kinds, {
    required bool readsState,
    required bool isPlainDart,
  }) {
    if (library.declaresMain ||
        library.created.any(CodeTaxonomy.appWidgets.contains)) {
      return null;
    }
    final types = library.publicTypes.toList();
    final classes = types.whereType<ClassDeclaration>().toList();
    final file = (
      library: library,
      kinds: kinds,
      readsState: readsState,
      isPlainDart: isPlainDart,
      types: types,
      classes: classes,
      widgets: classes.where(kinds.isWidget).toList(),
    );
    final stem = p.basenameWithoutExtension(library.file.path);
    for (final (:category, :declarations) in _placements) {
      final declared = declarations(file);
      if (declared.isEmpty) continue;
      final main =
          declared
              .where(
                (declaration) =>
                    ProjectName.normalize(typeNameOf(declaration)!) == stem,
              )
              .firstOrNull ??
          declared.first;
      return (category: category, main: main);
    }
    return null;
  }

  /// The screens [file] declares, making it a view.
  static List<CompilationUnitMember> _screensIn(_PlacedFile file) =>
      file.widgets.where(file.kinds.isScreen).toList();

  /// The widgets [file] declares, making it a widget when it declares only
  /// widgets and their states, none reading state, unless [_isNamedView].
  static List<CompilationUnitMember> _widgetsIn(_PlacedFile file) =>
      !file.readsState &&
          !_isNamedView(file.library, file.kinds) &&
          file.classes.every(file.kinds.isWidgetOrState)
      ? file.widgets
      : const [];

  /// The types holding data [file] declares, making it a model when it is
  /// plain Dart and declares no notifier nor class of static members only.
  static List<CompilationUnitMember> _modelsIn(_PlacedFile file) =>
      file.isPlainDart &&
          !file.classes.any(
            (c) => _FileTraits.isNamespace(c) || _FileTraits.isNotifier(c),
          )
      ? file.types.where(_FileTraits.isModelType).toList()
      : const [];
}
