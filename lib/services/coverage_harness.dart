import 'dart:io';

import 'package:analyzer/dart/ast/ast.dart';
import 'package:fide/models/dart_imports.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/services/parsed_source_file.dart';
import 'package:fide/services/project_config_reader.dart';
import 'package:path/path.dart' as p;

/// Writes the test file a coverage run adds to the project's tests so
/// the report counts every hand-written library of `lib`: it imports each
/// one, and `flutter test` reports the lines of every library a test
/// loads, those no test imports with no hits.
///
/// The file lives in the project's `.dart_tool` folder, out of the user's
/// sight and of version control. A library only a web app can load, as
/// it imports `dart:html` or the like itself or through another library of
/// the project, is left out, as the tests run on the Dart VM.
class CoverageHarness {
  /// Creates the harness.
  const CoverageHarness();

  /// The URIs of the libraries only a web app loads, and of the packages
  /// made of them, ending with `/`.
  static const List<String> _webOnly = [
    'dart:html',
    'dart:indexed_db',
    'dart:js',
    'dart:js_interop',
    'dart:js_interop_unsafe',
    'dart:js_util',
    'dart:svg',
    'dart:ui_web',
    'dart:web_audio',
    'dart:web_gl',
    'package:web/',
  ];

  /// The path of the test file importing every library of the project at
  /// [projectPath].
  static String pathIn(String projectPath) =>
      p.join(ProjectPaths(projectPath).fideDir, 'every_library_test.dart');

  /// The path of the test file importing the libraries of the project at
  /// [projectPath] a run measures again.
  static String changedPathIn(String projectPath) =>
      p.join(ProjectPaths(projectPath).fideDir, 'changed_libraries_test.dart');

  /// Whether the test file at [path] is one the harness writes, in the
  /// project at [projectPath].
  static bool isHarness(String projectPath, String path) =>
      p.equals(path, pathIn(projectPath)) ||
      p.equals(path, changedPathIn(projectPath));

  /// The libraries of the project's package the test file in the
  /// project at [projectPath] imports, by absolute path; none without the
  /// file.
  static Set<String> loadedIn(String projectPath) {
    final file = File(pathIn(projectPath));
    if (!file.existsSync()) return const {};
    final package = ProjectConfigReader.packageNameIn(projectPath);
    return {
      for (final directive in parseDart(
        file.readAsStringSync(),
      ).unit.directives.whereType<ImportDirective>())
        if (directive.uri.stringValue case final uri?)
          if (projectFileOfUri(
                uri,
                from: file.path,
                projectPath: projectPath,
                packageName: package,
              )
              case final library?)
            p.normalize(library),
    };
  }

  /// Writes the test file importing [loadable] in the project at
  /// [projectPath]; returns its path, or null, writing nothing, when the
  /// project has no package name or no library to load.
  String? write(String projectPath) =>
      _write(projectPath, pathIn(projectPath), loadable(projectPath));

  /// Writes the test file importing the libraries holding [changed],
  /// absolute paths of files of the project at [projectPath]; returns its
  /// path and those of [changed] it loads, whose lines a run then
  /// measures, or null, writing nothing, when it would load none.
  ({String path, Set<String> files})? writeChanged(
    String projectPath,
    Iterable<String> changed,
  ) {
    final sources = ParsedSourceFile.handWritten(projectPath, const [
      ProjectPaths.libFolder,
    ]).toSet();
    final libraryByFile = {
      for (final path in changed.map(p.normalize))
        if (sources.contains(path)) path: _libraryOf(path),
    };
    if (libraryByFile.isEmpty) return null;
    final holders = libraryByFile.values.toSet();
    final libraries = loadable(projectPath).where(holders.contains).toList();
    final path = _write(projectPath, changedPathIn(projectPath), libraries);
    if (path == null) return null;
    return (
      path: path,
      files: {
        for (final MapEntry(key: file, value: library) in libraryByFile.entries)
          if (libraries.contains(library)) file,
      },
    );
  }

  /// Writes at [path] a test importing [libraries] of the project at
  /// [projectPath]; returns [path], or null, writing nothing, without a
  /// package name or a library.
  static String? _write(
    String projectPath,
    String path,
    List<String> libraries,
  ) {
    final package = ProjectConfigReader.packageNameIn(projectPath);
    if (package == null || libraries.isEmpty) return null;
    final lib = ProjectPaths(projectPath).libDir;
    File(path)
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(
        [
          '// Written by FIDE for its coverage runs, so the report counts the',
          '// libraries no test imports. Do not edit: each run writes it again.',
          '// ignore_for_file: unused_import',
          importDirective('package:flutter_test/flutter_test.dart'),
          for (final library in libraries)
            importDirective(
              packageUriOf(package, p.relative(library, from: lib)),
            ),
          '',
          'void main() {',
          "  test('loads the libraries of $package', () {});",
          '}',
          '',
        ].join('\n'),
      );
    return path;
  }

  /// The library the file at [path] belongs to: the one it is a part of,
  /// else itself.
  static String _libraryOf(String path) => p.normalize(
    libraryFileOf(
      path,
      partOf: partOfUriIn(parseDart(File(path).readAsStringSync()).unit),
    ),
  );

  /// The hand-written libraries of `lib` of the project at [projectPath]
  /// the Dart VM loads ([ParsedSourceFile.handWritten] less part files and
  /// web-only libraries), in order.
  static List<String> loadable(String projectPath) {
    final package = ProjectConfigReader.packageNameIn(projectPath);
    final importers = <String, Set<String>>{};
    final webOnly = <String>{};
    final libraries = <String>[];
    for (final path in ParsedSourceFile.handWritten(projectPath, const [
      ProjectPaths.libFolder,
    ])) {
      final unit = parseDart(File(path).readAsStringSync()).unit;
      if (isPartFile(unit)) continue;
      libraries.add(path);
      for (final directive in unit.directives.whereType<NamespaceDirective>()) {
        final uri = directive.uri.stringValue;
        if (uri == null) continue;
        if (_webOnly.any(uri.startsWith)) webOnly.add(path);
        final imported = projectFileOfUri(
          uri,
          from: path,
          projectPath: projectPath,
          packageName: package,
        );
        if (imported != null) (importers[imported] ??= {}).add(path);
      }
    }
    final pending = [...webOnly];
    while (pending.isNotEmpty) {
      for (final importer in importers[pending.removeLast()] ?? const {}) {
        if (webOnly.add(importer)) pending.add(importer);
      }
    }
    return [
      for (final library in libraries)
        if (!webOnly.contains(library)) library,
    ];
  }
}
