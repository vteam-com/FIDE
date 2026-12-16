import 'dart:io';

import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/source/line_info.dart';
import 'package:fide/models/dart_imports.dart';
import 'package:fide/models/dart_package_config.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/models/package_declaration.dart';
import 'package:fide/models/package_name_use.dart';
import 'package:fide/models/package_usage.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/services/project_config_reader.dart';
import 'package:fide/services/project_file_walker.dart';
import 'package:logging/logging.dart';
import 'package:path/path.dart' as p;

/// Tells how much of a package a Dart or Flutter project uses, reading
/// the project's files and the package's without resolving them, as
/// fCheck's analyzers do: the files importing it, the names its imported
/// libraries export that those files use, and the declarations of the
/// package those names reach, directly or through others.
///
/// A name counts as used where a file importing the package writes it,
/// as the libraries it imports export it, `show` and `hide` applied; an
/// extension counts as used where the file calls one of its members, as
/// its name is rarely written. Names re-exported from other packages are
/// theirs, not the package's.
///
/// Evaluation: FIDE finds these itself for now; once they prove useful,
/// the analysis moves into fCheck.
class PackageUsageAnalyzer {
  /// Creates a stateless analyzer.
  const PackageUsageAnalyzer();

  /// Logs the files that can't be read.
  static final Logger _logger = Logger('PackageUsageAnalyzer');

  /// How much the project at [projectPath] uses [package]; null when its
  /// package config, which `pub get` writes, doesn't resolve the package,
  /// or it is one of the SDK's. Synchronous, so run it off the UI thread.
  PackageUsage? analyze(String projectPath, String package) {
    final configPath = p.join(projectPath, DartPackageConfig.file);
    final json = ProjectConfigReader.readIfExistsSync(configPath);
    if (json == null) return null;
    final config = DartPackageConfig.parse(json, configPath: configPath);
    final lib = config.libFolders[package];
    if (lib == null || config.isSdk('$packageScheme$package/')) return null;
    final libraries = _PackageLibraries(package, lib);
    final files = <String>[];
    final exported = <String>{};
    final uses = <String, List<SourceLocation>>{};
    final importPrefix = '$packageScheme$package/';
    for (final path in const ProjectFileWalker().dartFilesSync(projectPath)) {
      if (p.isWithin(libraries.root, path)) continue;
      // Only a file naming the package can import it: parse no other
      final parsed = _parse(path, naming: importPrefix);
      if (parsed == null) continue;
      final visible = libraries.visibleIn(parsed.unit);
      if (visible == null) continue;
      files.add(path);
      exported.addAll(visible.values);
      for (final declaration in parsed.unit.declarations) {
        for (final token in identifierTokens(declaration)) {
          if (visible[token.lexeme] case final name?) {
            (uses[name] ??= []).add(
              SourceLocation(path, parsed.lineInfo.lineAt(token.offset)),
            );
          }
        }
      }
    }
    return PackageUsage(
      package: package,
      root: libraries.root,
      files: files,
      names: [
        for (final name in uses.keys.toList()..sort())
          PackageNameUse(name, uses[name]!),
      ],
      exportedNames: exported.length,
      reached: libraries.reach(uses.keys),
      totalLines: libraries.totalLines,
    );
  }

  /// The file at [path] parsed; null when it can't be read, or when
  /// [naming] is given and its text doesn't hold it.
  static ParseStringResult? _parse(String path, {String? naming}) {
    try {
      final content = File(path).readAsStringSync();
      if (naming != null && !content.contains(naming)) return null;
      return parseDart(content);
    } on FileSystemException catch (e) {
      _logger.fine('Could not read $path', e);
      return null;
    }
  }
}

/// A top-level declaration of a package: the names it declares, those its
/// members add when it is an extension, the identifiers it refers to,
/// where it is and how many lines it spans.
class _Declaration {
  /// Creates the declaration [node] of the file at [path].
  _Declaration(CompilationUnitMember node, String path, LineInfo lines)
    : names = namesOf(node),
      label = switch (node) {
        ExtensionDeclaration(name: null, :final onClause?) =>
          'extension on ${onClause.extendedType}',
        _ => nameOf(node) ?? '',
      },
      members = node is ExtensionDeclaration
          ? {
              for (final member in node.body.members)
                if (member case MethodDeclaration(:final name)) name.lexeme,
            }
          : const {},
      references = {for (final token in identifierTokens(node)) token.lexeme},
      location = SourceLocation(
        path,
        lines.lineAt(node.firstTokenAfterCommentAndMetadata.offset),
      ),
      lines = lines.lineAt(node.end) - lines.lineAt(node.offset) + 1;

  /// The names it declares.
  final List<String> names;

  /// What it is called: its first name, or what an unnamed extension
  /// extends.
  final String label;

  /// The names of an extension's members, called without its name.
  final Set<String> members;

  /// The identifiers it writes.
  final Set<String> references;

  /// Where its name is.
  final SourceLocation location;

  /// How many lines it spans.
  final int lines;
}

/// A library of a package, its parts included: its declarations, the
/// libraries of the package it exports, with their combinators, and
/// those it imports.
class _Library {
  /// Creates a library of [declarations], [exports] and [imports].
  _Library(this.declarations, this.exports, this.imports);

  /// Its top-level declarations, its parts' too.
  final List<_Declaration> declarations;

  /// The package's libraries it exports, by absolute path, each with the
  /// combinators applied to it.
  final List<(String, List<Combinator>)> exports;

  /// The package's libraries it imports, by absolute path.
  final List<String> imports;
}

/// The libraries of a package, each parsed once, as the project's files
/// import them.
class _PackageLibraries {
  /// Creates the libraries of [package], whose `lib` folder is [lib].
  _PackageLibraries(this.package, this.lib) : root = p.dirname(lib);

  /// The package's name.
  final String package;

  /// Its `lib` folder.
  final String lib;

  /// Its folder, holding its pubspec.yaml.
  final String root;

  /// The libraries parsed, by absolute path; null for one unreadable.
  final Map<String, _Library?> _libraries = {};

  /// The public names each library exports, by absolute path, each
  /// mapped to the name it counts as: itself, or an extension's for its
  /// members.
  final Map<String, Map<String, String>> _exports = {};

  /// The names [unit] sees from the package, each mapped to the name it
  /// counts as; null when it imports or exports none of its libraries.
  Map<String, String>? visibleIn(CompilationUnit unit) {
    Map<String, String>? visible;
    for (final directive in unit.directives.whereType<NamespaceDirective>()) {
      for (final uri in [
        directive.uri,
        for (final configuration in directive.configurations) configuration.uri,
      ]) {
        final inLib = libPathOfUri(uri.stringValue ?? '', package);
        if (inLib == null) continue;
        final exported = _exportsOf(p.joinAll([lib, ...p.posix.split(inLib)]));
        (visible ??= {}).addAll(_combined(exported, directive.combinators));
      }
    }
    return visible;
  }

  /// The declarations of the package [names] reach, directly or through
  /// others they refer to, an extension through its members' names too,
  /// in file then line order.
  List<PackageDeclaration> reach(Iterable<String> names) {
    _loadAll();
    final byName = <String, List<_Declaration>>{};
    for (final library in _libraries.values.nonNulls) {
      for (final declaration in library.declarations) {
        // An extension is reached where its members are called, as its
        // name is rarely written
        for (final name in {...declaration.names, ...declaration.members}) {
          (byName[name] ??= []).add(declaration);
        }
      }
    }
    final reached = <_Declaration>{};
    final pending = [...names];
    while (pending.isNotEmpty) {
      for (final declaration in byName[pending.removeLast()] ?? const []) {
        if (reached.add(declaration)) pending.addAll(declaration.references);
      }
    }
    return [
      for (final declaration in reached)
        PackageDeclaration(
          declaration.label,
          declaration.location,
          declaration.lines,
        ),
    ]..sort(_byLocation);
  }

  /// The lines of every Dart file of the package's `lib` folder.
  int get totalLines {
    var total = 0;
    for (final path in const ProjectFileWalker().dartFilesSync(lib)) {
      try {
        total += File(path).readAsLinesSync().length;
      } on FileSystemException catch (e) {
        PackageUsageAnalyzer._logger.fine('Could not read $path', e);
      }
    }
    return total;
  }

  /// The public names the library at [path] exports, its own and those of
  /// the package's libraries it exports; a library already being read, in
  /// an export cycle, exports nothing more.
  Map<String, String> _exportsOf(String path) {
    if (_exports[path] case final known?) return known;
    final names = _exports[path] = <String, String>{};
    final library = _libraryAt(path);
    if (library == null) return names;
    for (final declaration in library.declarations) {
      for (final name in declaration.names.where(_isPublic)) {
        names[name] = name;
        for (final member in declaration.members.where(_isPublic)) {
          names.putIfAbsent(member, () => name);
        }
      }
    }
    for (final (exported, combinators) in library.exports) {
      names.addAll(_combined(_exportsOf(exported), combinators));
    }
    return names;
  }

  /// The library at [path], parsed once; null when it can't be read.
  _Library? _libraryAt(String path) => _libraries.putIfAbsent(path, () {
    final parsed = PackageUsageAnalyzer._parse(path);
    if (parsed == null) return null;
    final declarations = [
      for (final declaration in parsed.unit.declarations)
        _Declaration(declaration, path, parsed.lineInfo),
    ];
    final exports = <(String, List<Combinator>)>[];
    final imports = <String>[];
    for (final directive in parsed.unit.directives) {
      final target = switch (directive) {
        UriBasedDirective(:final uri) => _fileOf(uri.stringValue, path),
        _ => null,
      };
      if (target == null) continue;
      switch (directive) {
        case PartDirective():
          declarations.addAll(_libraryAt(target)?.declarations ?? const []);
        case ExportDirective(:final combinators):
          exports.add((target, combinators));
        case ImportDirective():
          imports.add(target);
        default:
      }
    }
    return _Library(declarations, exports, imports);
  });

  /// Parses every library of the package the ones read so far import or
  /// export, so [reach] sees each declaration they may refer to.
  void _loadAll() {
    final pending = [..._libraries.keys];
    while (pending.isNotEmpty) {
      final library = _libraryAt(pending.removeLast());
      if (library == null) continue;
      for (final path in [
        for (final (path, _) in library.exports) path,
        ...library.imports,
      ]) {
        if (!_libraries.containsKey(path)) pending.add(path);
      }
    }
  }

  /// The file of the package the directive [uri] of the file at [from]
  /// names; null for the SDK's libraries and other packages'.
  String? _fileOf(String? uri, String from) => uri == null
      ? null
      : projectFileOfUri(
          uri,
          from: from,
          projectPath: root,
          packageName: package,
        );

  /// [names] as [combinators] (`show`, `hide`) let them through; an
  /// extension's members follow its name.
  static Map<String, String> _combined(
    Map<String, String> names,
    List<Combinator> combinators,
  ) {
    bool passes(String name) => combinators.every(
      (combinator) => switch (combinator) {
        ShowCombinator(:final shownNames) => shownNames.any(
          (shown) => shown.name == name,
        ),
        HideCombinator(:final hiddenNames) => hiddenNames.every(
          (hidden) => hidden.name != name,
        ),
      },
    );
    return {
      for (final MapEntry(key: name, value: countsAs) in names.entries)
        if (passes(countsAs)) name: countsAs,
    };
  }

  /// Whether [name] is public, outside its library.
  static bool _isPublic(String name) => !Identifier.isPrivateName(name);

  /// Orders declarations by file, then line.
  static int _byLocation(PackageDeclaration a, PackageDeclaration b) {
    final byPath = a.location.path.compareTo(b.location.path);
    return byPath != 0 ? byPath : a.location.line.compareTo(b.location.line);
  }
}
