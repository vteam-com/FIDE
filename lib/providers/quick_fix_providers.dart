import 'package:fide/models/quick_fix.dart';
import 'package:fide/models/string_review.dart';
import 'package:fide/providers/package_updates_notifier.dart';
import 'package:fide/providers/project_editor.dart';
import 'package:fide/providers/project_overview_providers.dart';
import 'package:fide/providers/reference_finder_provider.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/services/analyzer_fixer.dart';
import 'package:fide/services/class_split_service.dart';
import 'package:fide/services/class_split_writer.dart';
import 'package:fide/services/color_contrast_fixer.dart';
import 'package:fide/services/compile_error_fixer.dart';
import 'package:fide/services/dead_code_remover.dart';
import 'package:fide/services/magic_number_fixer.dart';
import 'package:fide/services/quick_fix_handler.dart';
import 'package:fide/services/quick_fix_runner.dart';
import 'package:fide/services/source_writer.dart';
import 'package:fide/services/string_constants_extractor.dart';
import 'package:fide/services/string_fixer.dart';
import 'package:fide/services/string_localizer.dart';
import 'package:fide/services/string_lookup_passer.dart';
import 'package:fide/services/string_rewriter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Provides the [StringLookupPasser] behind the Pass a Lookup quick fix,
/// resolving the open project; null while no project is open.
final stringLookupPasserProvider = Provider<StringLookupPasser?>((ref) {
  final finder = ref.watch(referenceFinderProvider);
  final writer = ref.watch(sourceWriterProvider);
  if (finder == null || writer == null) return null;
  return StringLookupPasser(
    finder,
    writer,
    ref.read(l10nGeneratorProvider),
    ref.read(arbServiceProvider),
  );
});

/// Provides the [SourceWriter] fixes made by code write Dart files with,
/// checked to compile; null until the project is open.
final sourceWriterProvider = Provider<SourceWriter?>((ref) {
  final finder = ref.watch(referenceFinderProvider);
  if (finder == null) return null;
  return SourceWriter(
    finder,
    ref.read(codeFormatterProvider),
    ref.read(processRunnerProvider),
    () => ref.read(bundledDartProvider.future),
  );
});

/// Provides the [StringLocalizer] behind the Localize Strings quick fix,
/// writing through the open project's [sourceWriterProvider].
final stringLocalizerProvider = Provider<StringLocalizer>(
  (ref) => StringLocalizer(
    ref.watch(projectConfigReaderProvider),
    ref.watch(l10nGeneratorProvider),
    () => ref.read(sourceWriterProvider),
    arb: ref.watch(arbServiceProvider),
  ),
);

/// Provides the [StringConstantsExtractor] behind the Make string
/// constants quick fix and Share Strings, writing through the open
/// project's [sourceWriterProvider].
final stringConstantsExtractorProvider = Provider<StringConstantsExtractor>(
  (ref) => StringConstantsExtractor(
    () => ref.read(sourceWriterProvider),
    ref.watch(projectConfigReaderProvider),
  ),
);

/// Provides the [DeadCodeRemover] behind the Remove Dead Code quick fix,
/// checking through the open project's resolved analysis; null while no
/// project is open.
final deadCodeRemoverProvider = Provider<DeadCodeRemover?>((ref) {
  final writer = ref.watch(sourceWriterProvider);
  return writer == null ? null : DeadCodeRemover(writer);
});

/// Provides the rewriter of each [StringFix]: a new fix registers its
/// rewriter here. Passing lookups needs an open project.
final stringRewritersProvider = Provider<Map<StringFix, StringRewriter>>((ref) {
  final passer = ref.watch(stringLookupPasserProvider);
  return {
    StringFix.localizeStrings: LocalizeStringsRewriter(
      ref.read(stringLocalizerProvider),
    ),
    if (passer != null) StringFix.passLookup: PassLookupRewriter(passer),
    StringFix.makeConstants: MakeConstantsRewriter(
      ref.read(stringConstantsExtractorProvider),
    ),
  };
});

/// Provides the [StringFixer] reviewing and rewriting hardcoded strings.
final stringFixerProvider = Provider<StringFixer>(
  (ref) => StringFixer(ref.watch(stringRewritersProvider)),
);

/// Provides the handler of each [QuickFix]: a new fix registers its
/// handler here.
final quickFixHandlersProvider = Provider<Map<QuickFix, QuickFixHandler>>((
  ref,
) {
  final strings = ref.watch(stringFixerProvider);
  return {
    for (final fix in StringFix.values)
      fix.quickFix: StringFixHandler(strings, fix),
    QuickFix.fixCompileErrors: FixCompileErrorsHandler(
      ref.read(compileErrorFixerProvider),
    ),
    QuickFix.migrateToArb: MigrateToArbHandler(ref.read(arbMigratorProvider)),
    QuickFix.removeUnusedKeys: RemoveUnusedKeysHandler(
      ref.read(arbKeyRemoverProvider),
    ),
    QuickFix.removeDeadCode: RemoveDeadCodeHandler(
      // Read when they run: the remover and the resolution are the open
      // project's
      () => ref.read(deadCodeRemoverProvider),
      () => ref.read(referenceFinderProvider),
    ),
    QuickFix.removeDeadParameters: RemoveDeadParametersHandler(
      ref.read(deadParameterAnalyzerProvider),
      // Read when they run: the finder and the writer are the open
      // project's
      () => ref.read(referenceFinderProvider),
      () => ref.read(sourceWriterProvider),
    ),
    QuickFix.makeNumberConstants: MakeNumberConstantsHandler(
      const MagicNumberFixer(),
      // Read when they run: the finder and the writer are the open
      // project's
      () => ref.read(referenceFinderProvider),
      () => ref.read(sourceWriterProvider),
    ),
    QuickFix.sortMembers: SortMembersHandler(ref.read(codeReviewProvider)),
    QuickFix.sortDependencies: SortDependenciesHandler(
      ref.read(pubspecSorterProvider),
    ),
    QuickFix.specifyTypes: DartFixHandler(
      ref.read(dartFixerProvider),
      QuickFix.specifyTypes,
    ),
    QuickFix.removeUnusedImports: DartFixHandler(
      ref.read(dartFixerProvider),
      QuickFix.removeUnusedImports,
    ),
    QuickFix.applyDartFixes: ApplyDartFixesHandler(
      ref.read(analyzerFixerProvider),
    ),
    QuickFix.fixContrast: FixContrastHandler(
      ref.read(colorContrastAnalyzerProvider),
      // Read when it runs: the writer is the open project's
      () => switch (ref.read(sourceWriterProvider)) {
        final writer? => ColorContrastFixer(writer),
        null => null,
      },
    ),
    QuickFix.splitClasses: SplitClassesHandler(
      ref.read(classSplitWriterProvider),
    ),
    QuickFix.fixStates: FixStatesHandler(ref.read(classSplitWriterProvider)),
    QuickFix.translateKeys: TranslateKeysHandler(
      ref.read(arbTranslatorProvider),
    ),
    QuickFix.upgradePackages: UpgradePackagesHandler(
      // Read when it runs: the notifier checks the open project
      () => ref.read(packageUpdatesProvider.notifier).upgrade(),
    ),
    QuickFix.raiseSdkConstraint: RaiseSdkConstraintHandler(
      ref.read(projectMaintenanceServiceProvider).raiseSdkConstraints,
    ),
    QuickFix.addLintRules: AddLintRulesHandler(
      ref.read(projectMaintenanceServiceProvider).addLintRules,
      ref.read(analyzerFixerProvider),
    ),
    QuickFix.removeDeadPackages: RemoveDeadPackagesHandler(
      // Read when it runs: the notifier works on the open project
      () => ref.read(packageUpdatesProvider.notifier).remove(),
    ),
    QuickFix.removeCocoaPods: RemoveCocoaPodsHandler(
      ref.read(cocoaPodsMigratorProvider),
      ref.read(projectConfigReaderProvider),
    ),
  };
});

/// Provides the [CompileErrorFixer] behind Fix Compile Errors, the AI's Fix
/// Build and its `check_build`.
final compileErrorFixerProvider = Provider<CompileErrorFixer>(
  (ref) => CompileErrorFixer.ofDart(
    dart: () => ref.read(bundledDartProvider.future),
    environment: ref.read(loginShellEnvironmentProvider).load,
    git: ref.read(gitDiffsProvider),
    formatter: ref.read(codeFormatterProvider),
  ),
);

/// Provides the [AnalyzerFixer] behind Apply Dart Fixes and Add Lint Rules.
final analyzerFixerProvider = Provider<AnalyzerFixer>(
  (ref) => AnalyzerFixer(
    fixer: ref.read(dartFixerProvider),
    analyzer: ref.read(dartAnalyzerProvider),
    maintenance: ref.read(projectMaintenanceServiceProvider),
    // Read when it runs: the resolution is the open project's
    resolved: () => ref.read(referenceFinderProvider),
    walker: ref.read(projectFileWalkerProvider),
    formatter: ref.read(codeFormatterProvider),
  ),
);

/// Provides the [QuickFixRunner] behind the issue dialogs' quick fixes and
/// the AI's `run_quick_fix` hook.
final quickFixRunnerProvider = Provider<QuickFixRunner>(
  (ref) => QuickFixRunner(
    review: ref.read(codeReviewProvider),
    strings: ref.watch(stringFixerProvider),
    handlers: ref.watch(quickFixHandlersProvider),
    latest: ref.read(savedCodeMetricsProvider),
  ),
);

/// Provides the [ClassSplitService] behind the Organized view's split of
/// files with more than one public class.
final classSplitServiceProvider = Provider<ClassSplitService>(
  (ref) => ClassSplitService(
    () => requireDartSdkPath(ref),
    ref.read(codeFormatterProvider),
  ),
);

/// Provides the [ClassSplitWriter], the one way a class split reaches the
/// disk, around the editor's open documents.
final classSplitWriterProvider = Provider<ClassSplitWriter>(
  (ref) => ClassSplitWriter(
    ref.read(classSplitServiceProvider),
    ref.read(projectEditorProvider).applyMoves,
  ),
);
