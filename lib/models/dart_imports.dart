import 'package:analyzer/dart/ast/ast.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/models/project_paths.dart';
import 'package:path/path.dart' as p;

/// The scheme every package library URI starts with.
const String packageScheme = 'package:';

/// The scheme of the Dart SDK's libraries.
const String dartScheme = 'dart:';

/// The keyword starting an export directive.
const String _exportKeyword = 'export';

/// The keyword starting a part directive.
const String _partKeyword = 'part ';

/// The quoted URI of a directive line, in group 1.
final RegExp _quotedUri = RegExp(r"'([^']*)'");

/// Sort groups of [_uriOrder]: `dart:` URIs, `package:` ones, then
/// relative ones.
const String _dartUriGroup = '0';
const String _packageUriGroup = '1';
const String _relativeUriGroup = '2';

/// The package the `package:` [uri] names a library of, such as `fide`
/// for `package:fide/main.dart`; null for any other URI.
String? packageOfUri(String uri) => uri.startsWith(packageScheme)
    ? uri.substring(packageScheme.length).split('/').first
    : null;

/// The path in [packageName]'s `lib` folder, with `/` separators, of the
/// library the `package:` [uri] names, such as `src/a.dart` for
/// `package:app/src/a.dart`; null for another package's library, any
/// other URI, or no [packageName].
String? libPathOfUri(String uri, String? packageName) {
  if (packageName == null) return null;
  final ownPrefix = '$packageScheme$packageName/';
  return uri.startsWith(ownPrefix) ? uri.substring(ownPrefix.length) : null;
}

/// The file the directive [uri] of the file at [from], absolute, names: a
/// relative URI from [from]'s folder, or a `package:` URI of
/// [packageName], the project at [projectPath], in its `lib` folder; null
/// for any other URI.
String? projectFileOfUri(
  String uri, {
  required String from,
  required String projectPath,
  String? packageName,
}) => _fileOfUri(
  uri,
  from: from,
  lib: p.join(projectPath, ProjectPaths.libFolder),
  packageName: packageName,
  paths: p.context,
);

/// The project-relative path, with `/` separators, of the file the
/// directive [uri] of the project-relative file at [from] names, as
/// [projectFileOfUri] finds it; null for a library outside the project.
String? projectPathOfUri(
  String uri, {
  required String from,
  String? packageName,
}) => _fileOfUri(
  uri,
  from: from,
  lib: ProjectPaths.libFolder,
  packageName: packageName,
  paths: p.posix,
);

/// The file [uri] of the file at [from] names, written in [paths]' style:
/// in [lib] for a `package:` URI of [packageName], else from [from]'s
/// folder; null for any other URI.
String? _fileOfUri(
  String uri, {
  required String from,
  required String lib,
  required String? packageName,
  required p.Context paths,
}) {
  final inLib = libPathOfUri(uri, packageName);
  if (inLib != null) {
    return paths.normalize(paths.joinAll([lib, ...p.posix.split(inLib)]));
  }
  return relativeFileOfUri(uri, from: from, paths: paths);
}

/// The file the relative directive [uri] of the file at [from] names,
/// decoded as a URI; null for a URI with a scheme (`package:`, `dart:`),
/// which only [projectFileOfUri] resolves, or one that isn't a URI.
String? relativeFileOfUri(
  String uri, {
  required String from,
  p.Context? paths,
}) {
  final context = paths ?? p.context;
  final parsed = Uri.tryParse(uri);
  if (parsed == null || parsed.hasScheme) return null;
  return context.normalize(
    context.join(context.dirname(from), context.fromUri(parsed)),
  );
}

/// The library the file at [path] belongs to: the one its `part of`
/// directive names by the relative URI [partOf], else the file itself.
String libraryFileOf(String path, {required String? partOf}) =>
    (partOf == null ? null : relativeFileOfUri(partOf, from: path)) ?? path;

/// The `package:` URI of [packageName]'s file at [pathInLib], a path
/// relative to the package's `lib` folder, with `/` separators on every
/// platform.
String packageUriOf(String packageName, String pathInLib) =>
    '$packageScheme$packageName/${p.url.joinAll(p.split(pathInLib))}';

/// How the Dart file at [from] imports the file at [path] of the project
/// at [projectPath], the package [packageName]: the `package:` URI of a
/// file of `lib`, else a URI relative to [from].
String importUriOfFile(
  String path, {
  required String from,
  required String projectPath,
  required String packageName,
}) {
  final lib = ProjectPaths(projectPath).libDir;
  return p.isWithin(lib, path)
      ? packageUriOf(packageName, p.relative(path, from: lib))
      : relativeUriOf(path, from: from);
}

/// [uri], as the file at [declaredIn] imports it, as the file at [from]
/// imports the same library (see [importUriOfFile]); a URI with a scheme
/// is kept.
String movedImportUri(
  String uri, {
  required String declaredIn,
  required String from,
  required String projectPath,
  required String packageName,
}) {
  final parsed = Uri.parse(uri);
  if (parsed.hasScheme) return uri;
  return importUriOfFile(
    p.normalize(p.join(p.dirname(declaredIn), p.fromUri(parsed))),
    from: from,
    projectPath: projectPath,
    packageName: packageName,
  );
}

/// The relative URI the Dart file at [from] imports the file at [target]
/// with, with `/` separators on every platform.
String relativeUriOf(String target, {required String from}) =>
    p.url.joinAll(p.split(p.relative(target, from: p.dirname(from))));

/// Dart [content] importing [importUri] (see [withDirective]); unchanged
/// when an import already satisfies [isImported].
String withImport(
  String content,
  String importUri, {
  required bool Function(String) isImported,
}) {
  final directives = parseDart(content).unit.directives;
  final imports = directives.whereType<ImportDirective>();
  if (imports.any((import) => isImported(import.uri.stringValue ?? ''))) {
    return content;
  }
  return _withDirectiveAmong(content, directives, importDirective(importUri));
}

/// The directive importing [uri], under [prefix] when given.
String importDirective(String uri, {String? prefix}) =>
    "import '$uri'${prefix == null ? '' : ' as $prefix'};";

/// Dart [content] with the directive [line] (an import, export or part)
/// in URI order among the directives of its kind, `dart:` first, then
/// `package:`, then relative ones, as the `directives_ordering` lint
/// expects; else after the last directive it may follow, else at the top.
String withDirective(String content, String line) =>
    _withDirectiveAmong(content, parseDart(content).unit.directives, line);

/// [content], whose [directives] are already parsed, with the directive
/// [line], placed as [withDirective] places it.
String _withDirectiveAmong(
  String content,
  List<Directive> directives,
  String line,
) {
  final isPart = line.startsWith(_partKeyword);
  if (!isPart) {
    final isExport = line.startsWith(_exportKeyword);
    final peers = directives
        .whereType<NamespaceDirective>()
        .where((d) => (d is ExportDirective) == isExport)
        .toList();
    final key = _lineOrder(line);
    final next = peers
        .where((d) => _uriOrder(d.uri.stringValue ?? '').compareTo(key) > 0)
        .firstOrNull;
    if (next != null) {
      return content.replaceRange(next.offset, next.offset, '$line\n');
    }
    if (peers.isNotEmpty) {
      return content.replaceRange(peers.last.end, peers.last.end, '\n$line');
    }
  }
  final anchor = isPart
      ? directives.lastOrNull
      : directives.where((d) => d is! PartDirective).lastOrNull;
  if (anchor != null) {
    return content.replaceRange(anchor.end, anchor.end, '\n$line');
  }
  final firstPart = directives.whereType<PartDirective>().firstOrNull;
  final offset = firstPart?.offset ?? 0;
  return content.replaceRange(offset, offset, '$line\n\n');
}

/// Orders the directive lines [a] and [b] as [withDirective] places them.
int compareDirectiveLines(String a, String b) =>
    _lineOrder(a).compareTo(_lineOrder(b));

/// Sort key of the directive [line], by its quoted URI.
String _lineOrder(String line) =>
    _uriOrder(_quotedUri.firstMatch(line)?.group(1) ?? '');

/// Sort key of [uri] in [withDirective]'s order: its group, then the URI.
String _uriOrder(String uri) {
  final group = uri.startsWith(dartScheme)
      ? _dartUriGroup
      : uri.startsWith(packageScheme)
      ? _packageUriGroup
      : _relativeUriGroup;
  return '$group$uri';
}
