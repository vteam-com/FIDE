import 'dart:io';

import 'package:fcheck/fcheck.dart' as fcheck;
import 'package:fide/models/arb_keys.dart';
import 'package:fide/models/arb_message.dart';
import 'package:fide/models/arb_migration.dart';
import 'package:fide/models/dart_imports.dart';
import 'package:fide/models/dart_translations.dart';
import 'package:fide/models/hand_written_l10n.dart';
import 'package:fide/models/l10n_config.dart';
import 'package:fide/models/project_files.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/services/arb_service.dart';
import 'package:fide/services/code_formatter.dart';
import 'package:fide/services/dart_analyzer.dart';
import 'package:fide/services/dart_translations_parser.dart';
import 'package:fide/services/hand_written_l10n_parser.dart';
import 'package:fide/services/l10n_caller_rewrite.dart';
import 'package:fide/services/l10n_generator.dart';
import 'package:fide/services/project_config_reader.dart';
import 'package:fide/services/project_file_walker.dart';
import 'package:path/path.dart' as p;

/// Moves translations written as Dart localizations classes into ARB
/// files, once, so `flutter gen-l10n` can own the classes again.
///
/// fCheck's [fcheck.LocalizationSync] says which keys and hand-written code
/// the ARB files lack. The migration writes every locale's messages to its
/// ARB file, moves the hand-written code to its own file and imports it
/// where it is used, then regenerates the classes. When the project ends
/// up with more analyzer errors than before, every file is restored.
class ArbMigrator {
  /// Creates a migrator counting errors with [_analyzer], reading project
  /// settings with [_config], regenerating through [_generator] and
  /// formatting through [_formatter]; [translations] and [handWritten]
  /// read the Dart localizations files, [arb] writes the ARB files and
  /// [walker] lists the project's files.
  const ArbMigrator(
    this._analyzer,
    this._config,
    this._generator,
    this._formatter, {
    this._translations = const DartTranslationsParser(),
    this._handWritten = const HandWrittenL10nParser(),
    required this._arb,
    required this._walker,
  });

  /// Suffix of the file the hand-written code moves to.
  static const String _movedSuffix = '_extensions.dart';

  final CodeFormatter _formatter;

  final ProjectConfigReader _config;

  final L10nGenerator _generator;

  final HandWrittenL10nParser _handWritten;

  final DartTranslationsParser _translations;

  final DartAnalyzer _analyzer;

  final ArbService _arb;

  final ProjectFileWalker _walker;

  /// Migrates the project at [projectPath], whose generated class [sync]
  /// compared with its ARB files.
  Future<ArbMigration> migrate(
    String projectPath,
    fcheck.LocalizationSync sync,
  ) async {
    final config = await _config.l10nConfig(projectPath);
    final packageName = await _config.requirePackageName(projectPath);
    final outputDir = p.dirname(sync.generatedFilePath);
    final stem = p.basenameWithoutExtension(sync.generatedFilePath);
    final templateLocale = _templateLocaleOf(config);

    // Read everything first: nothing is written if a key cannot move
    final translations = await _readLocales(outputDir, stem, sync.outputClass);
    final templateTranslations = translations[templateLocale];
    if (templateTranslations == null) {
      throw Exception('No ${stem}_$templateLocale.dart to migrate from');
    }
    _checkSupported(translations);
    final generated = await File(sync.generatedFilePath).readAsString();
    final moved = _handWritten.extract(
      generated,
      sync.outputClass,
      sync.handWrittenMembers,
    );

    final movedPath = p.join(outputDir, '$stem$_movedSuffix');
    final callers = await _callers(
      projectPath,
      outputDir,
      stem,
      sync.outputClass,
      moved,
    );
    final movedUri = packageUriOf(
      packageName,
      p.relative(movedPath, from: ProjectPaths(projectPath).libDir),
    );
    final snapshot = await _snapshotOf(
      config.arbDirIn(projectPath),
      outputDir,
      [...callers.keys, movedPath],
    );
    final errorsBefore = await _analyzerErrors(projectPath);
    try {
      await _writeArbs(projectPath, config, translations, templateLocale);
      if (moved.source.isNotEmpty) {
        await _writeMoved(movedPath, stem, moved.source);
        await _importMoved(callers, movedUri, stem);
        // Once for all files, rather than a formatter run per file
        await _formatter.formatFiles([movedPath, ...callers.keys]);
      }
      await _generator.generateClasses(projectPath);
      await _checkNoNewErrors(projectPath, errorsBefore);
    } catch (e) {
      await _restore(snapshot, outputDir);
      throw Exception('Migration undone: $e');
    }
    return ArbMigration(
      keys: templateTranslations.messages.length,
      locales: translations.keys.toList(),
      movedCode: sync.handWrittenMembers,
      changedFiles: [...callers.keys, if (moved.source.isNotEmpty) movedPath],
    );
  }

  /// The locale of [config]'s template ARB file; throws when its name
  /// tells none.
  static String _templateLocaleOf(L10nConfig config) {
    final template = config.templateParts;
    if (template == null) {
      throw Exception('Unexpected template ARB name ${config.templateArbFile}');
    }
    return template.locale;
  }

  /// Throws when any of [translations] has keys that are not plain
  /// strings, which need a manual move.
  static void _checkSupported(Map<String, DartTranslations> translations) {
    final unsupported = {
      for (final dart in translations.values) ...dart.unsupported,
    };
    if (unsupported.isNotEmpty) {
      throw Exception(
        'These keys are not plain strings and need a manual move: '
        '${unsupported.join(', ')}',
      );
    }
  }

  /// Writes each locale's [translations] to its ARB file of the project at
  /// [projectPath], as [config] places them, the [templateLocale]'s with
  /// its placeholders.
  Future<void> _writeArbs(
    String projectPath,
    L10nConfig config,
    Map<String, DartTranslations> translations,
    String templateLocale,
  ) async {
    for (final MapEntry(key: locale, value: dart) in translations.entries) {
      await _writeArb(
        config.arbPathFor(projectPath, locale),
        locale,
        dart,
        withPlaceholders: locale == templateLocale,
      );
    }
  }

  /// Writes the hand-written [source] moved out of the `<stem>.dart`
  /// generated class to [movedPath], importing what it uses.
  static Future<void> _writeMoved(
    String movedPath,
    String stem,
    String source,
  ) => File(movedPath).writeAsString(
    "import 'package:flutter/widgets.dart';\n\n"
    "import '$stem.dart';\n\n$source\n",
  );

  /// Writes each of [callers]' rewritten content, importing [movedUri],
  /// the moved code's file named after [stem], when it does not yet.
  static Future<void> _importMoved(
    Map<String, String> callers,
    String movedUri,
    String stem,
  ) async {
    for (final MapEntry(key: path, value: content) in callers.entries) {
      await File(path).writeAsString(
        withImport(
          content,
          movedUri,
          isImported: (uri) => p.url.basename(uri) == '$stem$_movedSuffix',
        ),
      );
    }
  }

  /// Throws when the project at [projectPath] has more analyzer errors
  /// than [errorsBefore], the migration's count before it ran.
  Future<void> _checkNoNewErrors(String projectPath, int errorsBefore) async {
    final errorsAfter = await _analyzerErrors(projectPath);
    if (errorsAfter > errorsBefore) {
      throw Exception(
        'the project would have ${errorsAfter - errorsBefore} more '
        'analyzer errors',
      );
    }
  }

  /// Number of errors `dart analyze` reports in the project; throws when
  /// it can't analyze it, as the migration can't then be checked.
  Future<int> _analyzerErrors(String projectPath) async =>
      (await _analyzer.analyze(projectPath)).errorCount;

  /// Dart files under `lib` that use [moved] code, with their content
  /// after `outputClass.name` calls of moved statics drop the class and,
  /// when nothing else uses the class, its import goes; the generated
  /// files in [outputDir] excluded.
  Future<Map<String, String>> _callers(
    String projectPath,
    String outputDir,
    String stem,
    String outputClass,
    HandWrittenL10n moved,
  ) async {
    final callers = <String, String>{};
    if (moved.extensionMembers.isEmpty &&
        moved.topLevelNames.isEmpty &&
        moved.staticNames.isEmpty) {
      return callers;
    }
    await for (final file in _walker.walk(
      ProjectPaths(projectPath).libDir,
      extension: ProjectFiles.dartExtension,
    )) {
      final path = file.path;
      if (p.isWithin(outputDir, path) || p.equals(p.dirname(path), outputDir)) {
        continue;
      }
      final updated = L10nCallerRewrite.rewrite(
        await file.readAsString(),
        stem: stem,
        outputClass: outputClass,
        moved: moved,
      );
      if (updated != null) callers[path] = updated;
    }
    return callers;
  }

  /// Each locale's translations from the `<stem>_<locale>.dart` files in
  /// [outputDir].
  Future<Map<String, DartTranslations>> _readLocales(
    String outputDir,
    String stem,
    String outputClass,
  ) async {
    return {
      for (final path in await _walker.filesIn(
        outputDir,
        extension: ProjectFiles.dartExtension,
      ))
        if (L10nConfig.localeParts(p.basename(path))
            case (:final prefix, :final locale) when prefix == '${stem}_')
          locale: _translations.parse(
            await File(path).readAsString(),
            outputClass,
          ),
    };
  }

  /// Puts back every file of [snapshot] and deletes the Dart files
  /// generated in [outputDir] since.
  Future<void> _restore(Map<String, String?> snapshot, String outputDir) async {
    for (final path in await _walker.filesIn(
      outputDir,
      extension: ProjectFiles.dartExtension,
    )) {
      if (!snapshot.containsKey(path)) await File(path).delete();
    }
    for (final MapEntry(key: path, value: content) in snapshot.entries) {
      final file = File(path);
      if (content == null) {
        if (await file.exists()) await file.delete();
      } else {
        await file.writeAsString(content);
      }
    }
  }

  /// [_snapshot] of the ARB files in [arbDir], the Dart files in
  /// [outputDir] and [others], every file the migration may write.
  Future<Map<String, String?>> _snapshotOf(
    String arbDir,
    String outputDir,
    List<String> others,
  ) async => _snapshot([
    ...await _walker.filesIn(arbDir, extension: ArbService.arbExtension),
    ...await _walker.filesIn(outputDir, extension: ProjectFiles.dartExtension),
    ...others,
  ]);

  /// The content of each of [paths], null for files that do not exist.
  Future<Map<String, String?>> _snapshot(Iterable<String> paths) async => {
    for (final path in paths) path: await _config.readIfExists(path),
  };

  /// Writes [dart]'s messages into the ARB file at [path], keeping its
  /// other entries; [withPlaceholders] adds the `@key` placeholder types
  /// the template file declares.
  Future<void> _writeArb(
    String path,
    String locale,
    DartTranslations dart, {
    required bool withPlaceholders,
  }) async {
    await _arb.update(path, orElse: () => {ArbService.localeKey: locale}, (
      arb,
    ) {
      arb.addAll(dart.messages);
      if (!withPlaceholders) return;
      for (final MapEntry(:key, value: types) in dart.placeholders.entries) {
        final metadataKey = ArbKeys.metadataKeyOf(key);
        arb[metadataKey] = {
          ...?(arb[metadataKey] as Map<String, dynamic>?),
          ArbMessage.placeholdersKey: {
            for (final MapEntry(key: name, value: type) in types.entries)
              name: {ArbMessage.placeholderTypeKey: type},
          },
        };
      }
    });
  }
}
