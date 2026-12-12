part of 'package_inline_planner.dart';

/// The Dart files of a package's `lib`, each parsed once when first
/// read: which library each part belongs to and what each file exports,
/// so a copy of some of them takes along what they need to compile.
class _PackageFiles {
  /// Creates the index of the files of the package [usage] describes.
  _PackageFiles(this.usage);

  /// The package indexed.
  final PackageUsage usage;

  final Map<String, ParseStringResult> _parsed = {};

  /// The library each part file of the package belongs to, by path.
  late final Map<String, String> owners = {
    for (final library in const ProjectFileWalker().dartFilesSync(
      p.join(usage.root, ProjectPaths.libFolder),
    ))
      for (final part in parsedOf(
        library,
      ).unit.directives.whereType<PartDirective>())
        ?targetOf(part, library): library,
  };

  /// The file at [path], parsed.
  ParseStringResult parsedOf(String path) =>
      _parsed.putIfAbsent(path, () => parseDart(File(path).readAsStringSync()));

  /// The file of the package [directive], in the file at [from], names;
  /// null for the SDK's libraries and other packages'.
  String? targetOf(UriBasedDirective directive, String from) =>
      projectFileOfUri(
        directive.uri.stringValue ?? '',
        from: from,
        projectPath: usage.root,
        packageName: usage.package,
      );

  /// [library] and the files it exports, directly or through others,
  /// only those [follow] accepts followed, every one when null.
  Set<String> exported(String library, {bool Function(String)? follow}) {
    final found = <String>{};
    final pending = [library];
    while (pending.isNotEmpty) {
      final path = pending.removeLast();
      if (!File(path).existsSync() || !found.add(path)) continue;
      for (final directive in parsedOf(
        path,
      ).unit.directives.whereType<ExportDirective>()) {
        if (targetOf(directive, path) case final target?
            when follow?.call(target) ?? true) {
          pending.add(target);
        }
      }
    }
    return found;
  }

  /// [files] and the files their copy needs to compile: the library of
  /// each part, and each file an import or export of one names that
  /// exports one of them, directly or not, as a barrel does.
  Set<String> closed(Iterable<String> files) {
    final copied = {...files};
    var grown = true;
    while (grown) {
      grown = false;
      for (final path in [...copied]) {
        final needed = [
          ?owners[path],
          for (final directive in parsedOf(
            path,
          ).unit.directives.whereType<NamespaceDirective>())
            if (targetOf(directive, path) case final target?
                when !copied.contains(target) &&
                    exported(target).any(copied.contains))
              target,
        ];
        for (final file in needed) {
          grown = copied.add(file) || grown;
        }
      }
    }
    return copied;
  }
}
