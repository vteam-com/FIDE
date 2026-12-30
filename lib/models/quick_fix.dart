import 'package:fcheck/fcheck.dart' as fcheck;
import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/data_keys.dart';
import 'package:fide/models/file_extension.dart';
import 'package:fide/models/ignore_comment.dart';

/// What a quick fix did: one line for the user and the files it wrote.
typedef QuickFixOutcome = ({String summary, List<String> changedFiles});

/// A fix FIDE applies to a quality issue itself, editing the files with
/// its own code: instantly, or asking the model only for each translated
/// text. Each fix says which analyzer's issue offers it and when, so a new
/// fix is one entry here and one handler.
enum QuickFix {
  /// Fix the compile errors having a single right fix: a file moved, a
  /// rename left half done since the last commit, a missing import or
  /// semicolon, a slip in a name. Those with several are left, so it claims
  /// no code ([dartCodes]) and Fix with AI stays beside it.
  fixCompileErrors(
    QualityStrings.fixCompileErrors,
    QualityStrings.fixCompileErrorsPurpose,
    topics: {'compile error', 'compilation', 'build error', 'broken build'},
  ),

  /// Move hardcoded strings users read, with a `BuildContext`, into the
  /// template ARB file and look them up through the generated
  /// localizations class.
  localizeStrings(
    QualityStrings.localizeStrings,
    QualityStrings.localizeStringsPurpose,
    topics: {DataKeys.locali, 'l10n', 'hardcoded'},
    domain: fcheck.AnalyzerDomain.hardcodedStrings,
    appliesTo: _canLocalize,
  ),

  /// Localize hardcoded strings passed where no `BuildContext` is to a
  /// widget's `String` field, by making the field a lookup function the
  /// widget calls with its context.
  passLookup(
    QualityStrings.passALookup,
    QualityStrings.passLookupPurpose,
    topics: {DataKeys.locali, 'l10n', 'lookup'},
  ),

  /// Move translations written as Dart localizations classes into ARB
  /// files, once, so gen-l10n owns the classes again.
  migrateToArb(
    QualityStrings.migrateToArb,
    QualityStrings.migrateToArbPurpose,
    topics: {FileExtension.arb},
  ),

  /// Make hardcoded strings the code compares or looks up, such as
  /// Firestore collection and field names, named constants in one class.
  makeConstants(
    QualityStrings.makeStringConstants,
    QualityStrings.makeConstantsPurpose,
    topics: {'constant'},
    domain: fcheck.AnalyzerDomain.hardcodedStrings,
    appliesTo: _hasConstantStrings,
  ),

  /// Make each magic number fCheck finds a named constant of its file,
  /// typed and named after where it is written.
  makeNumberConstants(
    QualityStrings.makeNumberConstants,
    QualityStrings.makeNumberConstantsPurpose,
    topics: {'magic number', 'number constant'},
    domain: fcheck.AnalyzerDomain.magicNumbers,
  ),

  /// Remove the ARB keys the code never uses from every ARB file.
  removeUnusedKeys(
    QualityStrings.removeUnusedKeys,
    QualityStrings.removeUnusedKeysPurpose,
    topics: {'unused key', FileExtension.arb},
    domain: fcheck.AnalyzerDomain.localization,
    appliesTo: _solvesLocalizationProblems,
    localizationProblems: {'unusedKey'},
  ),

  /// Remove the dead code fCheck finds (the files nothing reaches, with
  /// the tests testing only them, and the declarations nothing uses) and
  /// the dead code `dart analyze` reports, which `dart fix` leaves.
  removeDeadCode(
    AppStrings.removeDeadCode,
    QualityStrings.removeDeadCodePurpose,
    topics: {'dead code', 'unused code', 'dead file'},
    domain: fcheck.AnalyzerDomain.deadCode,
    // The dead code `dart analyze` reports that `dart fix` leaves
    dartCodes: {
      ...IgnoreComment.unusedCodes,
      DataKeys.unusedLabel,
      DataKeys.deadCode,
    },
  ),

  /// Remove the parameters every call gives the same value, writing that
  /// value where their function reads it, and the arguments passing them.
  removeDeadParameters(
    QualityStrings.removeDeadParameters,
    QualityStrings.removeDeadParametersPurpose,
    topics: {'dead parameter', 'unused parameter', 'unused argument'},
  ),

  /// Sort the members of widget and `State` classes, and imports, in the
  /// order fCheck checks, with fCheck's own sorter.
  sortMembers(
    QualityStrings.sortMembers,
    QualityStrings.sortMembersPurpose,
    topics: {'sort'},
    domain: fcheck.AnalyzerDomain.sourceSorting,
  ),

  /// Sort the dependency sections of each `pubspec.yaml` by package
  /// name, as the `sort_pub_dependencies` lint asks, keeping each entry's
  /// comments.
  sortDependencies(
    QualityStrings.sortDependencies,
    QualityStrings.sortsTheDependenciesOfEach,
    topics: {'sort_pub', 'sort dependenc', 'dependencies not sorted'},
    dartCodes: {fcheck.PubspecDependencySorter.lintRule},
  ),

  /// Write the types the `always_specify_types` lint asks for, with
  /// `dart fix`, without the imports of their own file it adds.
  specifyTypes(
    QualityStrings.addTypes,
    QualityStrings.addsTheTypeAnnotationsThe,
    topics: {'always_specify', 'type annotation', 'missing type'},
    dartCodes: {'always_specify_types'},
  ),

  /// Remove the imports `dart analyze` finds unused, unnecessary or
  /// duplicated, with `dart fix`.
  removeUnusedImports(
    QualityStrings.removeUnusedImports,
    QualityStrings.removesTheImportsDartAnalyze,
    topics: {'unused import', 'unnecessary import', 'duplicate import'},
    dartCodes: {
      DataKeys.unusedImport,
      'unnecessary_import',
      'duplicate_import',
    },
  ),

  /// Apply the fixes `dart fix` has for the diagnostics `dart analyze`
  /// lists, such as a `final` modifier a newer language version refuses,
  /// for the codes no other fix claims ([claimedDartCodes]).
  applyDartFixes(
    QualityStrings.applyDartFixes,
    QualityStrings.applyDartFixesPurpose,
    topics: {'dart fix', 'automatic fix'},
  ),

  /// Draw each text and icon below WCAG 2 level AA with a color that
  /// reads on its fill: the on-color of the scheme role it is drawn on,
  /// or black or white on a fixed fill.
  fixContrast(
    QualityStrings.fixContrast,
    QualityStrings.drawsEachTextAndIcon,
    topics: {'contrast', 'wcag'},
  ),

  /// Leave each file with one public class, as fCheck's one class per
  /// file rule asks: a widget's public `State`, part of its widget, becomes
  /// private, and every other public class but one moves into its own
  /// file.
  splitClasses(
    QualityStrings.splitClasses,
    QualityStrings.splitClassesPurpose,
    topics: {'split', 'class per file'},
    domain: fcheck.AnalyzerDomain.oneClassPerFile,
  ),

  /// Put each widget's `State` where Flutter's convention does: beside
  /// its widget, in its file, private unless other files of the app name
  /// it, no test reaching into it.
  fixStates(
    QualityStrings.fixStates,
    QualityStrings.fixStatesPurpose,
    topics: {'widget state', 'state class'},
  ),

  /// Raise the dependency constraints to their latest resolvable
  /// versions, which often bring Swift Package Manager support.
  upgradePackages(
    QualityStrings.upgradePackages,
    QualityStrings.upgradePackagesPurpose,
    topics: {'upgrade', DataKeys.outdated, 'dependenc'},
  ),

  /// Raise the Dart and Flutter SDK constraints of an app's pubspec.yaml
  /// to the oldest SDKs its locked packages accept, as pubspec.lock tells.
  raiseSdkConstraint(
    QualityStrings.raiseSdkConstraint,
    QualityStrings.raisesTheSdkConstraintsOf,
    topics: {'sdk constraint', 'minimum sdk', 'environment'},
  ),

  /// Turn on the recommended lint rules: add `flutter_lints` (`lints`
  /// for plain Dart) as a dev dependency, include its rules in
  /// `analysis_options.yaml`, then apply what `dart fix` fixes of them.
  addLintRules(
    QualityStrings.addLintRules,
    QualityStrings.addsTheRecommendedLintRules,
    topics: {'lint', 'analysis_options', 'analysis options'},
  ),

  /// Remove the dependencies nothing of the project uses from its
  /// pubspec.yaml, plugins left to the user.
  removeDeadPackages(
    QualityStrings.removeDeadPackages,
    QualityStrings.removesThePackagesNothingImports,
    topics: {'dead package', 'unused package', 'unused dependenc'},
  ),

  /// Remove CocoaPods from the iOS and macOS projects once no plugin
  /// needs it, leaving Swift Package Manager alone.
  removeCocoaPods(
    QualityStrings.removeCocoaPods,
    QualityStrings.removeCocoaPodsPurpose,
    topics: {'cocoapod', 'podfile'},
  ),

  /// Translate missing, empty or untranslated ARB keys one short prompt at
  /// a time, FIDE writing the ARB files.
  translateKeys(
    QualityStrings.translate,
    QualityStrings.translateKeysPurpose,
    usesAi: true,
    topics: {'translat'},
    domain: fcheck.AnalyzerDomain.localization,
    appliesTo: _solvesLocalizationProblems,
    localizationProblems: {
      'empty',
      'missing',
      'placeholderMismatch',
      'unchanged',
    },
  );

  const QuickFix(
    this.label,
    this.purpose, {
    required this.topics,
    this.usesAi = false,
    this.domain,
    this._appliesTo = _always,
    this.localizationProblems = const {},
    this.dartCodes = const {},
  });

  /// Name of the fix, on its button and tooltip.
  final String label;

  /// What the fix does, for the AI choosing it: a phrase following the
  /// fix's name, such as "makes … named constants".
  final String purpose;

  /// Whether the fix asks the model, so it runs as a task in the AI panel.
  final bool usesAi;

  /// Starts of words, lowercase, a request names the fix's subject with,
  /// such as `locali` for localize and localization: the AI agent is
  /// offered only the fixes a request names, as it would otherwise run a
  /// whole-project fix on its own.
  final Set<String> topics;

  /// Whether [request] names the fix's subject, one of its [topics].
  bool isNamedIn(String request) {
    final text = request.toLowerCase();
    return topics.any(text.contains);
  }

  /// The analyzer whose issue offers the fix, when [appliesTo] its
  /// findings; null for fixes offered elsewhere.
  final fcheck.AnalyzerDomain? domain;

  /// The `dart analyze` diagnostic codes the fix clears, such as
  /// `sort_pub_dependencies`: the Dart analyzer's issues offer it when
  /// they list one; none for fixes of fCheck's findings.
  final Set<String> dartCodes;

  /// The `dart analyze` codes a fix of their own clears, such as
  /// `unused_import`: [applyDartFixes] leaves them to it.
  static Set<String> get claimedDartCodes => {
    for (final fix in values) ...fix.dartCodes,
  };

  /// Which of [codes] no fix of their own claims ([claimedDartCodes]),
  /// left to [applyDartFixes].
  static Set<String> unclaimedAmong(Set<String> codes) =>
      codes.difference(claimedDartCodes);

  /// The fixes clearing problems of [codes], `dart analyze`'s, in the order
  /// they run: each code's own, then [applyDartFixes] for the codes none
  /// claims, those of [fixable] alone when given.
  static List<QuickFix> clearing(Set<String> codes, {Set<String>? fixable}) => [
    for (final fix in values)
      if (fix.dartCodes.any(codes.contains)) fix,
    if (unclaimedAmong(fixable?.intersection(codes) ?? codes).isNotEmpty)
      applyDartFixes,
  ];

  /// fCheck's localization problems the fix solves, such as `missing`;
  /// none for fixes not working on ARB keys.
  final Set<String> localizationProblems;

  /// Whether the fix can solve some of the findings in its metrics.
  final bool Function(QuickFix fix, fcheck.ProjectMetrics metrics) _appliesTo;

  /// Whether the fix can solve some of [metrics]' findings of its
  /// [domain].
  bool appliesTo(fcheck.ProjectMetrics metrics) => _appliesTo(this, metrics);

  /// Whether the fix solves fCheck's localization problem [detail].
  bool solves(fcheck.LocalizationIssueDetail detail) =>
      localizationProblems.contains(detail.problemType.name);

  /// Any findings: the analyzer's issue alone calls for the fix.
  static bool _always(QuickFix _, fcheck.ProjectMetrics _) => true;

  /// Whether strings can be localized: the project is localized, its
  /// translations are in the ARB files, and some strings have a
  /// `BuildContext`.
  static bool _canLocalize(QuickFix _, fcheck.ProjectMetrics metrics) =>
      metrics.usesLocalization &&
      metrics.localizationSync?.isInSync != false &&
      metrics.hardcodedStringIssues.any(
        (issue) => issue.site?.buildContextName != null,
      );

  /// Whether some strings have no interpolations, so they can be named
  /// constants.
  static bool _hasConstantStrings(QuickFix _, fcheck.ProjectMetrics metrics) =>
      metrics.hardcodedStringIssues.any(
        (issue) => issue.site?.interpolations.isEmpty ?? false,
      );

  /// Whether [metrics] has localization problems [fix] solves.
  static bool _solvesLocalizationProblems(
    QuickFix fix,
    fcheck.ProjectMetrics metrics,
  ) => metrics.localizationIssues.any((issue) => issue.details.any(fix.solves));
}
