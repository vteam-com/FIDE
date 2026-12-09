import 'package:fide/models/l10n_config.dart';
import 'package:fide/services/arb_service.dart';
import 'package:fide/services/file_entry_service.dart';
import 'package:path/path.dart' as p;

/// The files of a project's locales, laid out as its `l10n.yaml` says:
/// creates and removes their ARB files and the file `flutter gen-l10n`
/// leaves behind for a language no locale is left of, and tells which of
/// them the project has.
///
/// Kept apart from `LocalizationSetup`, which only coordinates the steps,
/// so the disk side goes through the injected [ArbService] and
/// [FileEntryService].
class LocaleFiles {
  final ArbService _arb;

  final FileEntryService _entries;

  /// Creates the locale files reading and writing ARB files with [arb]
  /// and checking and deleting files with [entries].
  const LocaleFiles({
    this._arb = const ArbService(),
    this._entries = const FileEntryService(),
  });

  /// Writes the ARB file of [locale] in the project at [projectPath],
  /// whose gen-l10n settings are [config], named like the template's and
  /// holding only its `@@locale`; returns its path, or null when [locale]
  /// has one already.
  Future<String?> create(
    String projectPath,
    L10nConfig config,
    String locale,
  ) async {
    final path = config.arbPathFor(projectPath, locale);
    if (_entries.exists(path)) return null;
    await _arb.write(path, {ArbService.localeKey: locale});
    return path;
  }

  /// Writes [arb] as the ARB file of [locale] in the project at
  /// [projectPath], whose gen-l10n settings are [config].
  Future<void> write(
    String projectPath,
    L10nConfig config,
    String locale,
    Map<String, dynamic> arb,
  ) => _arb.write(config.arbPathFor(projectPath, locale), arb);

  /// The template ARB file of the project at [projectPath], whose gen-l10n
  /// settings are [config], decoded; null when it has none.
  Future<Map<String, dynamic>?> template(
    String projectPath,
    L10nConfig config,
  ) => _arb.read(config.templatePathIn(projectPath));

  /// The paths of the ARB files of the project at [projectPath], whose
  /// gen-l10n settings are [config], by the locale their names give; a
  /// file naming none is left out.
  Future<Map<String, String>> byLocale(
    String projectPath,
    L10nConfig config,
  ) async => {
    for (final path in await _arb.arbFilesIn(config.arbDirIn(projectPath)))
      ?L10nConfig.localeOf(p.basename(path)): path,
  };

  /// Whether the project at [projectPath], whose gen-l10n settings are
  /// [config], has any ARB file.
  Future<bool> hasArbFiles(String projectPath, L10nConfig config) async =>
      (await _arb.arbFilesIn(config.arbDirIn(projectPath))).isNotEmpty;

  /// Whether the project at [projectPath], whose gen-l10n settings are
  /// [config], has generated its localization classes.
  bool hasGeneratedClasses(String projectPath, L10nConfig config) =>
      _entries.exists(config.generatedPathIn(projectPath));

  /// Deletes the ARB file at [path].
  Future<void> delete(String path) => _entries.delete(path, isDirectory: false);

  /// Deletes the file generated for [language] in the project at
  /// [projectPath], whose gen-l10n settings are [config], which
  /// `flutter gen-l10n` leaves behind once no locale of it remains;
  /// nothing when there is none.
  Future<void> deleteGenerated(
    String projectPath,
    L10nConfig config,
    String language,
  ) async {
    final path = config.generatedLanguagePathIn(projectPath, language);
    if (_entries.exists(path)) await _entries.delete(path, isDirectory: false);
  }
}
