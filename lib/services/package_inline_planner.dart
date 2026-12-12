import 'dart:io';

import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:fide/constants/core_constants.dart';
import 'package:fide/constants/data_keys.dart';
import 'package:fide/models/dart_imports.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/models/import_graph.dart';
import 'package:fide/models/package_inline_plan.dart';
import 'package:fide/models/package_usage.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/pubspec.dart';
import 'package:fide/models/text_edit.dart';
import 'package:fide/services/project_config_reader.dart';
import 'package:fide/services/project_file_walker.dart';
import 'package:path/path.dart' as p;

part 'package_inline_planner.package_inline_exception.dart';

/// Plans inlining a package into the project, by code alone, reading the
/// files without resolving them: the package's files holding the code
/// the project reaches are copied into `lib/third_party/<package>`, each
/// headed by where it came from, without the declarations nothing
/// reaches nor the directives naming the files left behind, with the
/// package's license beside them; the project's imports of the package
/// then name the copy. The change must add no Layers issue.
///
/// Only a small package the project depends on directly, whose license
/// lets its code be copied, and that the copy can stand in for, is
/// inlined: no plugin, nothing bundled, no commands, and no dependency
/// the project doesn't declare itself ([blockerOf]).
class PackageInlinePlanner {
  /// Creates a stateless planner.
  const PackageInlinePlanner();

  /// What the license files of the licenses letting code be copied, kept
  /// under its notice, say: MIT, BSD and Apache 2.0.
  static const List<String> _permissiveLicenses = [
    'Permission is hereby granted, free of charge',
    'Redistribution and use in source and binary forms',
    'Apache License',
  ];

  /// Why the project at [projectPath] can't inline the package [usage]
  /// describes; null when it can. Synchronous, so run it off the UI
  /// thread.
  String? blockerOf(String projectPath, PackageUsage usage) {
    final name = usage.package;
    final project = _pubspecIn(projectPath);
    final package = _pubspecIn(usage.root);
    if (project == null || package == null) return 'its pubspec is missing';
    if (!project.dependencies.containsKey(name)) {
      return 'it is not a dependency of the app';
    }
    if (usage.isUnused) return 'no file of the project imports it';
    if (package.isPlugin) return 'it is a plugin, with native code';
    if (package.bundlesFiles) return 'it bundles assets or fonts';
    if (package.hasExecutables) return 'it has commands';
    final missing = [
      for (final dependency in package.dependencies.keys)
        if (dependency != Pubspec.flutterKey &&
            !project.dependencies.containsKey(dependency))
          dependency,
    ];
    if (missing.isNotEmpty) {
      return 'it depends on ${missing.join(', ')}, which the app does not';
    }
    if (_licenseOf(usage.root) case final license?
        when _permissiveLicenses.any(license.value.contains)) {
      return usage.reachedLines > AppMetric.inlinePackageMaxLines
          ? 'the project uses ${usage.reachedLines} of its lines, over '
                '${AppMetric.inlinePackageMaxLines}'
          : null;
    }
    return 'its license is not MIT, BSD or Apache';
  }

  /// The plan inlining the package [usage] describes into the project at
  /// [projectPath]. Synchronous, so run it off the UI thread.
  ///
  /// Throws a [PackageInlineException] when it can't be inlined, as
  /// [blockerOf] says, or when the copy would add a Layers issue.
  PackageInlinePlan plan(String projectPath, PackageUsage usage) {
    if (blockerOf(projectPath, usage) case final reason?) {
      throw PackageInlineException('${usage.package} is not inlined: $reason.');
    }
    final app = _pubspecIn(projectPath)!;
    final package = _pubspecIn(usage.root)!;
    final name = usage.package;
    final paths = ProjectPaths(projectPath);
    final relativeFolder = p.posix.join(DataKeys.thirdPartyFolder, name);
    final folder = p.join(paths.libDir, relativeFolder);
    final packageLib = p.join(usage.root, ProjectPaths.libFolder);
    final copyUri = '$packageScheme${app.name}/$relativeFolder/';
    final kept = <String, Set<int>>{};
    for (final declaration in usage.reached) {
      final location = declaration.location;
      (kept[location.path] ??= {}).add(location.line);
    }
    final copied = {...kept.keys};
    final edited = <String, String>{};
    for (final path in usage.files) {
      final content = File(path).readAsStringSync();
      final edits = <TextEdit>[];
      for (final uri in _directiveUris(parseDart(content).unit)) {
        final inLib = libPathOfUri(uri.stringValue ?? '', name);
        if (inLib == null) continue;
        copied.add(p.joinAll([packageLib, ...p.posix.split(inLib)]));
        edits.add(uriEdit(uri, '$copyUri$inLib'));
      }
      edited[path] = TextEdit.applyAll(content, edits);
    }
    final header =
        '// Inlined from ${package.name} ${package.version ?? ''}, under the '
        'license in ${DataKeys.licenseFile} beside this file.\n';
    final copy = _PackageCopy(usage, kept, copied, copyUri);
    final copies = {
      for (final source in copied)
        p.join(folder, p.relative(source, from: packageLib)):
            header + copy.of(source),
    };
    _checkLayers(paths, {...copies, ...edited}, app.name);
    final license = _licenseOf(usage.root)!;
    return PackageInlinePlan(
      package: name,
      folder: folder,
      copies: copies,
      edited: edited,
      license: MapEntry(p.join(folder, DataKeys.licenseFile), license.value),
      lines: usage.reachedLines,
    );
  }

  /// Throws a [PackageInlineException] when writing [contents], by
  /// absolute path, into the project [paths] names, the package
  /// [packageName], adds a Layers issue, as fCheck judges it.
  static void _checkLayers(
    ProjectPaths paths,
    Map<String, String> contents,
    String? packageName,
  ) {
    final relative = paths.relativeOf;
    final before = ImportGraph.parse({
      for (final path in const ProjectFileWalker().dartFilesSync(paths.libDir))
        relative(path): File(path).readAsStringSync(),
    }, packageName: packageName);
    final after = before.updated({
      for (final MapEntry(key: path, value: content) in contents.entries)
        relative(path): content,
    }, packageName: packageName);
    final added = ImportGraph.compareIssues(
      before.layerIssues,
      after.layerIssues,
    ).added;
    if (added.isNotEmpty) {
      throw PackageInlineException(
        'Inlining would add a Layers issue: ${added.first.message}',
      );
    }
  }

  /// The URIs of [unit]'s imports and exports, their conditional ones
  /// included.
  static Iterable<StringLiteral> _directiveUris(CompilationUnit unit) => [
    for (final directive
        in unit.directives.whereType<NamespaceDirective>()) ...[
      directive.uri,
      for (final configuration in directive.configurations) configuration.uri,
    ],
  ];

  /// The edit writing [to] in place of the URI [uri] holds, its quotes
  /// kept.
  static TextEdit uriEdit(StringLiteral uri, String to) =>
      TextEdit.range(uri.offset + 1, uri.end - 1, to);

  /// The pubspec.yaml in [folder]; null when it is missing.
  static Pubspec? _pubspecIn(String folder) {
    final yaml = ProjectConfigReader.readIfExistsSync(
      p.join(folder, Pubspec.fileName),
    );
    return yaml == null ? null : Pubspec.parse(yaml);
  }

  /// The license file of the package at [root], its text by its path;
  /// null when it has none.
  static MapEntry<String, String>? _licenseOf(String root) {
    final directory = Directory(root);
    if (!directory.existsSync()) return null;
    for (final file in directory.listSync().whereType<File>()) {
      if (p.basename(file.path).startsWith(DataKeys.licenseFile)) {
        return MapEntry(file.path, file.readAsStringSync());
      }
    }
    return null;
  }
}

/// The files of a package copied into the project, each parsed once: the
/// declarations kept in each, the names they declare and refer to, and
/// the files of the copy each directive names.
class _PackageCopy {
  /// Creates the copy of [copied], the files of the package [usage]
  /// describes, keeping the declarations starting on the lines [kept]
  /// lists by file, the copy's `package:` URIs starting with [copyUri].
  _PackageCopy(this.usage, this.kept, this.copied, this.copyUri);

  /// The package copied.
  final PackageUsage usage;

  /// The lines the declarations kept start on, by file.
  final Map<String, Set<int>> kept;

  /// The package's files copied, by absolute path.
  final Set<String> copied;

  /// What the `package:` URIs of the copy start with.
  final String copyUri;

  /// The files copied, parsed, by path.
  late final Map<String, ParseStringResult> _parsed = {
    for (final path in copied) path: parseDart(File(path).readAsStringSync()),
  };

  /// The file at [source] as copied: the declarations kept and the
  /// directives naming a file of the copy, its `package:` URIs naming the
  /// copy, each import of a file re-exporting others importing instead
  /// the files declaring what [source] uses, which keeps the package's
  /// own import cycles out of the project; its library name, which the
  /// copy no longer needs, dropped.
  String of(String source) {
    final parsed = _parsed[source]!;
    final content = parsed.content;
    final imported = {
      for (final directive
          in parsed.unit.directives.whereType<ImportDirective>())
        ?_targetOf(directive, source),
    };
    final edits = <TextEdit>[];
    for (final directive in parsed.unit.directives) {
      final target = directive is UriBasedDirective
          ? _targetOf(directive, source)
          : null;
      if (directive is LibraryDirective ||
          (target != null && !copied.contains(target))) {
        edits.add(
          TextEdit.wholeLines(content, directive.offset, directive.end),
        );
      } else if (_rewiredImport(directive, target, source, imported)
          case final rewired?) {
        edits.add(
          TextEdit.wholeLines(
            content,
            directive.offset,
            directive.end,
            rewired,
          ),
        );
      } else if (directive case UriBasedDirective(:final uri)) {
        final inLib = libPathOfUri(uri.stringValue ?? '', usage.package);
        if (inLib != null) {
          edits.add(PackageInlinePlanner.uriEdit(uri, '$copyUri$inLib'));
        }
      }
    }
    for (final declaration in parsed.unit.declarations) {
      if (!_isKept(declaration, source)) {
        edits.add(
          TextEdit.wholeLines(content, declaration.offset, declaration.end),
        );
      }
    }
    return TextEdit.applyAll(content, edits);
  }

  /// The imports [source] writes in place of [directive] when it is an
  /// import of [target] that only re-exports what [source] uses: those of
  /// the files declaring it that [imported] lacks; null when it stays.
  String? _rewiredImport(
    Directive directive,
    String? target,
    String source,
    Set<String> imported,
  ) {
    if (directive is! ImportDirective || target == null) return null;
    final files = _importsInstead(directive, target, source);
    if (files == null) return null;
    String uriOf(String file) =>
        p.url.joinAll(p.split(p.relative(file, from: p.dirname(source))));
    return [
      for (final file in files)
        if (!imported.contains(file)) "import '${uriOf(file)}';\n",
    ].join();
  }

  /// The files of the copy [source] imports in place of [directive], an
  /// import of [target] that only re-exports what [source] uses, as
  /// written without a prefix or `show` and `hide`; null when [source]
  /// uses what [target] itself declares, so the import stays.
  List<String>? _importsInstead(
    ImportDirective directive,
    String target,
    String source,
  ) {
    if (directive.prefix != null ||
        directive.combinators.isNotEmpty ||
        directive.configurations.isNotEmpty) {
      return null;
    }
    final uses = _referencedIn(source);
    final providers = [
      for (final file in _exported(target))
        if (_declaredIn(file).any(uses.contains)) file,
    ];
    return providers.contains(target) ? null : providers;
  }

  /// [library] and the files of the copy it exports, directly or not.
  Set<String> _exported(String library) {
    final found = <String>{};
    final pending = [library];
    while (pending.isNotEmpty) {
      final path = pending.removeLast();
      if (!found.add(path)) continue;
      for (final directive
          in _parsed[path]!.unit.directives.whereType<ExportDirective>()) {
        if (_targetOf(directive, path) case final target?
            when copied.contains(target)) {
          pending.add(target);
        }
      }
    }
    return found;
  }

  /// The names the declarations kept in [path] declare, an extension's
  /// members included, as they are used without its name.
  Set<String> _declaredIn(String path) => {
    for (final declaration in _kept(path)) ...[
      ...namesOf(declaration),
      for (final member in membersOf(declaration))
        if (declaration is ExtensionDeclaration && member is MethodDeclaration)
          member.name.lexeme,
    ],
  };

  /// The names the declarations kept in [path] write.
  Set<String> _referencedIn(String path) => {
    for (final declaration in _kept(path))
      for (final token in identifierTokens(declaration)) token.lexeme,
  };

  /// The declarations kept in [path].
  Iterable<CompilationUnitMember> _kept(String path) => _parsed[path]!
      .unit
      .declarations
      .where((declaration) => _isKept(declaration, path));

  /// Whether [declaration], in [path], is kept: it starts on a line
  /// [kept] lists.
  bool _isKept(CompilationUnitMember declaration, String path) =>
      kept[path]?.contains(
        _parsed[path]!.lineInfo.lineAt(
          declaration.firstTokenAfterCommentAndMetadata.offset,
        ),
      ) ??
      false;

  /// The file of the package [directive], in the file at [from], names;
  /// null for the SDK's libraries and other packages'.
  String? _targetOf(UriBasedDirective directive, String from) =>
      projectFileOfUri(
        directive.uri.stringValue ?? '',
        from: from,
        projectPath: usage.root,
        packageName: usage.package,
      );
}
