import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/action_outcome.dart';
import 'package:fide/models/arb_translation.dart';
import 'package:fide/models/language_catalog.dart';
import 'package:fide/models/localization_data.dart';
import 'package:fide/models/localization_state.dart';
import 'package:fide/models/readable_error.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/project_actions.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/services/arb_service.dart';
import 'package:fide/services/l10n_generator.dart';
import 'package:fide/services/localization_setup.dart';
import 'package:fide/services/process_runner.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';

/// The Localization panel's state for the open project, inspected when the
/// panel opens and reloaded when the string issues change, e.g. after
/// Localize Strings rewrote the ARB files.
final localizationControllerProvider =
    NotifierProvider.autoDispose<LocalizationController, LocalizationState>(
      LocalizationController.new,
    );

/// Inspects a project's localization setup, loads its ARB files and runs
/// the Localization panel's actions, each marking the state busy until it
/// ends, whether it succeeds or fails.
class LocalizationController extends Notifier<LocalizationState>
    with ProjectActions<LocalizationState> {
  static final Logger _logger = Logger('LocalizationController');

  /// Message for a generation attempted without `generate: true`.
  static const String missingGenerateFlag =
      LocalizationStrings.cannotGenerateLocalizationClassesPlease;

  /// Loads and compares the project's ARB files.
  late ArbService _arb;

  /// Runs `flutter gen-l10n`.
  late L10nGenerator _generator;

  /// Reloads the ARB files an action adds or removes, which refreshes the
  /// views derived from them.
  late ReloadWritten _reloadWritten;

  /// Inspects and changes the project's localization setup.
  late LocalizationSetup _setup;

  /// The project localized; null without one.
  String? _projectPath;

  @override
  String? get projectPath => _projectPath;

  /// Inspects the open project's localization, again each time its string
  /// issues change.
  @override
  LocalizationState build() {
    _projectPath = ref.watch(currentProjectPathProvider);
    _setup = ref.watch(localizationSetupProvider);
    _generator = ref.watch(l10nGeneratorProvider);
    _arb = ref.watch(arbServiceProvider);
    _reloadWritten = ref.watch(openDocumentsProvider.notifier).reloadWritten;
    ref.listen(stringIssuesProvider, (previous, next) {
      // Each analysis of the overview lists the issues anew: reload only
      // when they changed, not after every save
      if (previous != null && next != null && !listEquals(previous, next)) {
        reload();
      }
    });
    reload();
    return LocalizationState.initial;
  }

  /// Adds [locale] to the project, as [LocalizationSetup.addLocale] does,
  /// and reloads.
  Future<ActionOutcome?> addLocale(String locale) => _changeLocale(
    locale,
    _setup.addLocale,
    failure: LocalizationStrings.addVerb,
    success: LocalizationStrings.added,
  );

  /// Generates the localization classes with `flutter gen-l10n`, once the
  /// pubspec enables code generation.
  Future<ActionOutcome?> generateClasses() {
    return runAction(LocalizationStrings.generateTheClasses, _busy, (
      projectPath,
    ) async {
      final checks = await _setup.inspect(projectPath);
      if (!checks.hasGenerateFlag) {
        return const ActionOutcome.failure(missingGenerateFlag);
      }
      await _generator.generateClasses(projectPath);
      await reload();
      return const ActionOutcome.success(
        LocalizationStrings.localizationClassesGeneratedSuccessfully,
      );
    });
  }

  /// Sets localization up and wires it into the app widget; [onStep] is
  /// told about each step.
  Future<ActionOutcome?> initialize({ProcessOutputCallback? onStep}) {
    return runAction(LocalizationStrings.initializeLocalizationAction, _busy, (
      projectPath,
    ) async {
      await _setup.initializeLocalization(projectPath, onStep: onStep);
      onStep?.call(LocalizationStrings.wiringApp);
      final appFile = await _setup.wireApp(projectPath);
      await reload();
      return ActionOutcome.success(
        LocalizationStrings.localizationInitialized(appFile),
      );
    });
  }

  /// Inspects the project's localization setup, then loads its ARB files.
  Future<void> reload() async {
    final projectPath = this.projectPath;
    if (projectPath == null) return;
    // The ref of this build: unmounted once disposed or built again
    final built = ref;
    try {
      final checks = await _setup.inspect(projectPath);
      if (!built.mounted) return;
      updateState(
        (state) => state.copyWith(checks: checks, checkFailed: false),
      );
    } catch (e) {
      _logger.severe('Error checking localization status: $e');
      if (!built.mounted) return;
      updateState((state) => state.copyWith(checkFailed: true));
    }
    await _loadArbFiles(projectPath);
  }

  /// Removes [locale] from the project, as
  /// [LocalizationSetup.removeLocale] does, and reloads.
  Future<ActionOutcome?> removeLocale(String locale) => _changeLocale(
    locale,
    _setup.removeLocale,
    failure: LocalizationStrings.removeVerb,
    success: LocalizationStrings.removed,
  );

  /// The translation of [comparison]'s template value into [locale],
  /// written to that locale's ARB file, with the template's description of
  /// the key; null when there is no template value or no ARB file for
  /// [locale].
  ArbTranslation? translationOf(ArbComparison comparison, String locale) {
    final source = comparison.englishValue;
    final target = state.arbFileOf(locale);
    if (source == null || target == null) return null;
    return ArbTranslation(
      key: comparison.key,
      source: source,
      description: comparison.description,
      language: LanguageCatalog.nameOf(locale),
      arbPath: target.path,
    );
  }

  /// Wires the generated localizations into the app widget.
  Future<ActionOutcome?> wireApp() {
    return runAction(LocalizationStrings.wireTheAppAction, _busy, (
      projectPath,
    ) async {
      final appFile = await _setup.wireApp(projectPath);
      await reload();
      return ActionOutcome.success(
        LocalizationStrings.appFileUpdatedSuccessfully(appFile),
      );
    });
  }

  /// Runs [change] of [locale]'s ARB file, which returns the file's path,
  /// as an action ending in [success] or [failure] followed by the
  /// locale's label, then reloads the file in the editor and the panel.
  Future<ActionOutcome?> _changeLocale(
    String locale,
    Future<String> Function(String projectPath, String locale) change, {
    required String failure,
    required String success,
  }) {
    final label = LanguageCatalog.labelOf(locale);
    return runAction(AppStrings.actionOn(failure, label), _busy, (
      projectPath,
    ) async {
      await _reloadWritten([await change(projectPath, locale)]);
      await reload();
      return ActionOutcome.success(AppStrings.actionOn(success, label));
    });
  }

  /// Loads and compares the ARB files of the project at [projectPath].
  Future<void> _loadArbFiles(String projectPath) async {
    // The ref of this build: unmounted once disposed or built again
    final built = ref;
    try {
      final arbFiles = await _arb.loadProject(projectPath);
      if (!built.mounted) return;
      updateState(
        (state) => state.copyWith(
          arbFiles: arbFiles.valid,
          comparisons: arbFiles.comparisons,
          malformedArbFiles: arbFiles.malformed,
          templateLocale: arbFiles.templateLocale,
          failed: (message: null),
        ),
      );
    } on Exception catch (e) {
      if (!built.mounted) return;
      updateState(
        (state) => state.copyWith(
          failed: (
            message: ReadableError.failed(
              LocalizationStrings.loadTheArbFiles,
              e,
            ),
          ),
        ),
      );
    }
  }

  /// Marks the state busy or idle.
  static LocalizationState _busy(LocalizationState state, bool busy) =>
      state.copyWith(isBusy: busy);
}
