/// The providers of the localization services: ARB files, `flutter gen-l10n`
/// and the localization quick fixes.
library;

import 'package:fide/providers/ai_service_providers.dart';
import 'package:fide/providers/build_service_providers.dart';
import 'package:fide/providers/platform_service_providers.dart';
import 'package:fide/services/arb_key_remover.dart';
import 'package:fide/services/arb_migrator.dart';
import 'package:fide/services/arb_service.dart';
import 'package:fide/services/arb_translator.dart';
import 'package:fide/services/l10n_generator.dart';
import 'package:fide/services/locale_files.dart';
import 'package:fide/services/localization_setup.dart';
import 'package:fide/services/string_constants_extractor.dart';
import 'package:fide/services/string_localizer.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Provides the [L10nGenerator] running `flutter gen-l10n` for every
/// service that rewrites ARB files.
final l10nGeneratorProvider = Provider<L10nGenerator>(
  (ref) => L10nGenerator(
    ref.watch(processRunnerProvider),
    arb: ref.watch(arbServiceProvider),
  ),
);

/// Provides the shared [LocalizationSetup] for project l10n setup.
final localizationSetupProvider = Provider<LocalizationSetup>(
  (ref) => LocalizationSetup(
    ref.watch(processRunnerProvider),
    ref.watch(projectConfigReaderProvider),
    ref.watch(l10nGeneratorProvider),
    localeFiles: ref.watch(localeFilesProvider),
    files: ref.watch(fileContentReaderProvider),
    entries: ref.watch(fileEntryServiceProvider),
    walker: ref.watch(projectFileWalkerProvider),
  ),
);

/// Provides the [LocaleFiles] that write and remove a project's locale
/// files.
final localeFilesProvider = Provider<LocaleFiles>(
  (ref) => LocaleFiles(
    arb: ref.watch(arbServiceProvider),
    entries: ref.watch(fileEntryServiceProvider),
  ),
);

/// Provides the [StringLocalizer] behind the Localize Strings quick fix.
final stringLocalizerProvider = Provider<StringLocalizer>(
  (ref) => StringLocalizer(
    ref.watch(projectConfigReaderProvider),
    ref.watch(l10nGeneratorProvider),
    ref.watch(codeFormatterProvider),
    arb: ref.watch(arbServiceProvider),
  ),
);

/// Provides the [ArbMigrator] behind the Migrate to ARB quick fix.
final arbMigratorProvider = Provider<ArbMigrator>(
  (ref) => ArbMigrator(
    ref.watch(dartAnalyzerProvider),
    ref.watch(projectConfigReaderProvider),
    ref.watch(l10nGeneratorProvider),
    ref.watch(codeFormatterProvider),
    arb: ref.watch(arbServiceProvider),
    walker: ref.watch(projectFileWalkerProvider),
  ),
);

/// Provides the [ArbKeyRemover] behind the Remove Unused Keys quick fix.
final arbKeyRemoverProvider = Provider<ArbKeyRemover>(
  (ref) => ArbKeyRemover(
    ref.watch(projectConfigReaderProvider),
    ref.watch(l10nGeneratorProvider),
    arb: ref.watch(arbServiceProvider),
  ),
);

/// Provides the [ArbTranslator] behind Translate with AI and the
/// Localization panel's per-key translation.
final arbTranslatorProvider = Provider<ArbTranslator>(
  (ref) => ArbTranslator(
    ref.watch(chatModelProvider),
    ref.watch(projectConfigReaderProvider),
    ref.watch(l10nGeneratorProvider),
    arb: ref.watch(arbServiceProvider),
  ),
);

/// Provides the [StringConstantsExtractor] behind the Make string
/// constants quick fix.
final stringConstantsExtractorProvider = Provider<StringConstantsExtractor>(
  (ref) => StringConstantsExtractor(
    ref.watch(codeFormatterProvider),
    ref.watch(projectConfigReaderProvider),
  ),
);

/// Provides the shared [ArbService] for reading and writing ARB files.
final arbServiceProvider = Provider<ArbService>(
  (ref) => ArbService(
    ref.watch(projectConfigReaderProvider),
    ref.watch(fileContentReaderProvider),
    ref.watch(projectFileWalkerProvider),
  ),
);
