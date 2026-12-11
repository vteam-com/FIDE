import 'dart:io' show FileSystemException;

import 'package:fide/models/dart_imports.dart';
import 'package:fide/models/preview_scan.dart';
import 'package:fide/services/file_content_reader.dart';
import 'package:fide/services/preview_registry.dart';
import 'package:fide/services/preview_scanner.dart';
import 'package:fide/services/project_config_reader.dart';
import 'package:path/path.dart' as p;

/// Where the Preview panel's previews come from in a project: the
/// library a part file belongs to, scanned, and the registry the
/// project's preview host reads.
class PreviewSources {
  /// Creates the sources reading files with [_reader], the project's
  /// configuration with [_config] and previews with [_scanner].
  const PreviewSources(this._reader, this._config, this._scanner);

  /// Reads the project's files.
  final FileContentReader _reader;

  /// Reads the project's package name and localization settings.
  final ProjectConfigReader _config;

  /// Finds the previews of a file.
  final PreviewScanner _scanner;

  /// The library the part file at [path] of the project at [projectPath],
  /// scanned as [scan], belongs to, scanned; null when [path] is no part,
  /// or its library can't be found or read.
  Future<({String path, PreviewScan scan})?> libraryOf(
    String path,
    PreviewScan scan,
    String projectPath,
  ) async {
    final uri = scan.partOf;
    if (uri == null) return null;
    final library = projectFileOfUri(
      uri,
      from: path,
      projectPath: projectPath,
      packageName: await _config.packageName(projectPath),
    );
    if (library == null || !await _reader.exists(library)) return null;
    try {
      final libraryScan = _scanner.scan(await _reader.read(library));
      return libraryScan.isPart ? null : (path: library, scan: libraryScan);
    } on FileSystemException {
      return null;
    }
  }

  /// The registry of the project at [projectPath], with its generated
  /// localizations when they exist.
  Future<PreviewRegistry> registry(String projectPath) async {
    final name = await _config.packageName(projectPath);
    final l10n = await _config.l10nConfig(projectPath);
    final hasL10n =
        !l10n.syntheticPackage &&
        await _reader.exists(l10n.generatedPathIn(projectPath));
    return PreviewRegistry(
      projectPath: projectPath,
      packageName: name ?? p.basename(projectPath),
      l10n: hasL10n ? l10n : null,
    );
  }
}
