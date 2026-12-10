import 'package:fide/services/arb_service.dart';
import 'package:fide/services/file_content_reader.dart';
import 'package:fide/services/file_entry_service.dart';
import 'package:fide/services/l10n_generator.dart';
import 'package:fide/services/locale_files.dart';
import 'package:fide/services/localization_setup.dart';
import 'package:fide/services/process_runner.dart';
import 'package:fide/services/project_config_reader.dart';
import 'package:fide/services/project_file_walker.dart';
import 'package:fide/services/project_search_service.dart';

// The services working on a project on disk, wired as the app's
// providers wire them, for tests reading and writing real files.

/// Lists a project's files on disk.
const ProjectFileWalker diskWalker = ProjectFileWalker();

/// Reads and writes files on disk.
const FileContentReader diskReader = FileContentReader();

/// Creates, renames and deletes entries on disk.
const FileEntryService diskEntries = FileEntryService();

/// Reads a project's pubspec and `l10n.yaml` on disk.
const ProjectConfigReader diskConfig = ProjectConfigReader();

/// Reads and writes ARB files on disk.
const ArbService diskArb = ArbService(diskConfig, diskReader, diskWalker);

/// Writes and removes locale files on disk.
const LocaleFiles diskLocaleFiles = LocaleFiles(
  arb: diskArb,
  entries: diskEntries,
);

/// Searches files on disk.
const ProjectSearchService diskSearch = ProjectSearchService(
  reader: diskReader,
);

/// The generator running `flutter gen-l10n` through [runner], writing ARB
/// files on disk.
L10nGenerator diskL10nGenerator(ProcessRunner runner) =>
    L10nGenerator(runner, arb: diskArb);

/// The localization setup running commands through [runner] and
/// generating with [generator], on disk.
LocalizationSetup diskLocalizationSetup(
  ProcessRunner runner,
  L10nGenerator generator,
) => LocalizationSetup(
  runner,
  diskConfig,
  generator,
  localeFiles: diskLocaleFiles,
  files: diskReader,
  entries: diskEntries,
  walker: diskWalker,
);
