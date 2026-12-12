import 'package:fide/models/localization_checks.dart';
import 'package:fide/models/localization_data.dart';
import 'package:fide/models/localization_status.dart';

/// What the Localization panel shows for the open project, kept by
/// `LocalizationController`.
class LocalizationState {
  /// Nothing inspected yet.
  static const LocalizationState initial = LocalizationState();

  /// Latest file checks; null until the project has been inspected.
  final LocalizationChecks? checks;

  /// Whether the last inspection failed.
  final bool checkFailed;

  /// The ARB files that parsed.
  final List<ArbFile> arbFiles;

  /// Per-key comparison across [arbFiles].
  final List<ArbComparison> comparisons;

  /// Paths of the ARB files that are not valid JSON objects.
  final List<String> malformedArbFiles;

  /// Why loading the ARB files failed, if it did.
  final String? loadError;

  /// Whether an action (setup, generation, translation...) is running.
  final bool isBusy;

  /// The locale of the ARB file the others are compared against and fall
  /// back to; null until the files are loaded, or without any.
  final String? templateLocale;

  /// Creates a state.
  const LocalizationState({
    this.checks,
    this.checkFailed = false,
    this.arbFiles = const [],
    this.comparisons = const [],
    this.malformedArbFiles = const [],
    this.loadError,
    this.isBusy = false,
    this.templateLocale,
  });

  /// The locales of [arbFiles], sorted.
  List<String> get locales => ArbFile.localesOf(arbFiles);

  /// The ARB file of [locale], or null when it has none.
  ArbFile? arbFileOf(String? locale) =>
      arbFiles.where((file) => file.languageCode == locale).firstOrNull;

  /// The status that picks which view to show.
  LocalizationStatus get status {
    if (checkFailed) return LocalizationStatus.error;
    return checks?.status ?? LocalizationStatus.checking;
  }

  /// Returns a copy with the given fields replaced; [loadError] is
  /// replaced by [failed]'s message when given, as it can become null.
  LocalizationState copyWith({
    LocalizationChecks? checks,
    bool? checkFailed,
    List<ArbFile>? arbFiles,
    List<ArbComparison>? comparisons,
    List<String>? malformedArbFiles,
    ({String? message})? failed,
    bool? isBusy,
    String? templateLocale,
  }) {
    return LocalizationState(
      checks: checks ?? this.checks,
      checkFailed: checkFailed ?? this.checkFailed,
      arbFiles: arbFiles ?? this.arbFiles,
      comparisons: comparisons ?? this.comparisons,
      malformedArbFiles: malformedArbFiles ?? this.malformedArbFiles,
      loadError: failed == null ? loadError : failed.message,
      isBusy: isBusy ?? this.isBusy,
      templateLocale: templateLocale ?? this.templateLocale,
    );
  }
}
