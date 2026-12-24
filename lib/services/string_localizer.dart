import 'dart:io';

import 'package:fcheck/fcheck.dart' as fcheck;
import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/arb_keys.dart';
import 'package:fide/models/dart_imports.dart';
import 'package:fide/models/hardcoded_string.dart';
import 'package:fide/models/l10n_config.dart';
import 'package:fide/models/localization_plan.dart';
import 'package:fide/models/lookup_rewrite.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/string_rewrite.dart';
import 'package:fide/models/text_edit.dart';
import 'package:fide/services/arb_service.dart';
import 'package:fide/services/hardcoded_string_finder.dart';
import 'package:fide/services/l10n_generator.dart';
import 'package:fide/services/project_config_reader.dart';
import 'package:fide/services/source_writer.dart';
import 'package:path/path.dart' as p;

/// Localizes hardcoded strings without AI: [plan] lists the strings
/// fCheck located that can become lookups, and [apply] moves the ones the
/// user picked into the template ARB file, replaces them with lookups of
/// the generated localizations class, then regenerates the class.
///
/// fCheck says where each string is and which `BuildContext` and `const`
/// keywords surround it; this class only edits the text.
class StringLocalizer {
  /// Creates a localizer reading project settings with [_config],
  /// regenerating through [_generator], writing the open project's files
  /// with the writer [_writer] returns, null while none is open, and
  /// reading ARB files with [arb].
  const StringLocalizer(
    this._config,
    this._generator,
    this._writer, {
    required this._arb,
  });

  /// Reason for strings with no `BuildContext` to look them up with.
  static const String noContext = LocalizationStrings.withoutABuildContext;

  /// Reason for strings with braces, read as ARB placeholders.
  static const String braces = LocalizationStrings.withBraces;

  /// The change a failed compile check names.
  static const String _action = LocalizationStrings.localizingStrings;

  final SourceWriter? Function() _writer;

  final ProjectConfigReader _config;

  final L10nGenerator _generator;

  final ArbService _arb;

  /// The strings [metrics] found in the project at [projectPath] that can
  /// become lookups, for the user to pick from; throws when the project
  /// has no valid template ARB file or its translations are not in ARB.
  Future<LocalizationPlan> plan(
    String projectPath,
    fcheck.ProjectMetrics metrics,
  ) async {
    final config = await _config.l10nConfig(projectPath);
    // Throws without a valid template ARB file
    await readTemplate(projectPath, config, arb: _arb);
    final packageName = await _config.requirePackageName(projectPath);
    final sync = metrics.localizationSync;
    if (sync != null && !sync.isInSync) {
      throw Exception(
        LocalizationStrings.translationsLiveOutsideArb(
          p.basename(sync.generatedFilePath),
        ),
      );
    }

    final found = await HardcodedStringFinder.find(
      metrics,
      reject: (string) => string.site.buildContextName == null
          ? noContext
          : string.message.isExpressible
          ? null
          : braces,
    );
    return LocalizationPlan(
      projectPath: projectPath,
      config: config,
      importUri: config.importUri(packageName),
      candidates: found.candidates,
      rejected: found.rejected,
      skipped: found.skipped,
    );
  }

  /// Replaces the [selected] strings of [plan] with lookups, adds their
  /// messages to the template ARB file and regenerates the localizations
  /// class; throws, changing nothing, when the lookups don't compile.
  Future<StringRewrite> apply(
    LocalizationPlan plan,
    Iterable<HardcodedString> selected,
  ) async {
    final writer = _writer() ?? (throw StateError(AppStrings.noProjectIsOpen));
    final config = plan.config;
    final arb = await readTemplate(plan.projectPath, config, arb: _arb);
    final keys = ArbKeys(arb);
    final (:byFile, :skipped) = HardcodedStringFinder.selection(
      plan.candidates,
      plan.skipped,
      selected,
    );
    var localized = 0;
    final rewritten = <String, String>{};
    for (final MapEntry(key: path, value: strings) in byFile.entries) {
      final rewrite = rewriteSource(
        await File(path).readAsString(),
        strings,
        config: config,
        keys: keys,
        importUri: plan.importUri,
      );
      if (rewrite.changed > 0) {
        HardcodedStringFinder.count(
          skipped,
          HardcodedStringFinder.changedFile,
          rewrite.changed,
        );
      }
      if (rewrite.localized == 0) continue;
      rewritten[path] = rewrite.content;
      localized += rewrite.localized;
    }
    Future<Map<String, String>> check() => writer.checked(rewritten, _action);
    // The lookups compile only once the keys are generated
    final contents = keys.added.isEmpty
        ? await check()
        : await _generator.withTemplate(plan.projectPath, config, {
            ...arb,
            ...keys.added,
          }, check);
    // Once for all files, rather than a write and format per file
    await writer.write(contents);
    return StringRewrite(
      action: LocalizationStrings.localized,
      rewritten: localized,
      changedFiles: contents.keys.toList(),
      skipped: skipped,
    );
  }

  /// [content] with each of [strings] replaced by its lookup under a key
  /// from [keys], the `const` keywords around them removed, and
  /// [importUri] imported; with how many strings were replaced and how
  /// many were not because the file changed since the analysis.
  static ({String content, int localized, int changed}) rewriteSource(
    String content,
    Iterable<HardcodedString> strings, {
    required L10nConfig config,
    required ArbKeys keys,
    required String importUri,
  }) {
    // The same keyword removed for two strings is one edit
    final edits = <TextEdit>{};
    var changed = 0;
    for (final HardcodedString(:site, :message) in strings) {
      final contextName = site.buildContextName;
      if (contextName == null ||
          !HardcodedStringFinder.isStringAt(content, site)) {
        changed++;
        continue;
      }
      final key = keys.keyFor(message);
      edits.add(
        TextEdit(
          site.offset,
          site.length,
          message.lookup(config.lookup(contextName), key),
        ),
      );
      edits.addAll(constKeywordRemovals(content, site.constKeywordOffsets));
    }
    final localized = strings.length - changed;
    if (localized == 0) {
      return (content: content, localized: 0, changed: changed);
    }

    return (
      content: withImport(
        TextEdit.applyAll(content, edits),
        importUri,
        isImported: config.isOutputImport,
      ),
      localized: localized,
      changed: changed,
    );
  }

  /// The entries of the project's template ARB file, read with [arb];
  /// throws when it is missing or invalid.
  static Future<Map<String, dynamic>> readTemplate(
    String projectPath,
    L10nConfig config, {
    required ArbService arb,
  }) async {
    final templatePath = config.templatePathIn(projectPath);
    final template = await arb.read(templatePath);
    if (template == null) {
      throw Exception(
        LocalizationStrings.noValidTemplatePathSetUpLocalization(
          ProjectPaths(projectPath).relativeOf(templatePath),
        ),
      );
    }
    return template;
  }
}
