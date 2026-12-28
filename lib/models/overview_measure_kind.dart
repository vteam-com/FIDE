import 'package:fide/constants/app_strings.dart';

/// What one line of the project overview measures, in the order the
/// overview lists them, each opening the view or tab reviewing it in full.
enum OverviewMeasureKind {
  /// fCheck's analyzers, whose issues are the quality's.
  code(QualityStrings.fCheck, isQualitySource: true),

  /// What `dart analyze` finds.
  dartAnalyzer(
    QualityStrings.dartAnalyzer,
    isQualitySource: true,
    isFailureAnIssue: true,
  ),

  /// The lock file, SDK constraints, lint rules and large files.
  setup(QualityStrings.projectSetup, isQualitySource: true),

  /// The texts and colors reading at WCAG 2 level AA, a source of the
  /// quality, whose issue tells what fails.
  accessibility(
    AppStrings.accessibility,
    isQualitySource: true,
    isFailureAnIssue: true,
  ),

  /// The parameters every call gives the same value.
  deadParameters(QualityStrings.deadParameters, isQualitySource: true),

  /// The packages pub.dev has newer versions of.
  packages(AppStrings.packages),

  /// The packages at risk, weak or used by nothing.
  packageHealth(QualityStrings.packageHealth, isQualitySource: true),

  /// The code coverage of the last full test run.
  coverage(AppStrings.codeCoverage),

  /// The spelling of the project's text.
  spelling(AppStrings.spelling),

  /// The translations of the project's texts.
  localization(AppStrings.localization),

  /// How fCheck layers the project's files, a source of the quality, whose
  /// issue tells what fails.
  architecture(AppStrings.architecture, isQualitySource: true),

  /// The platforms the project has an app for, and CocoaPods on Apple's.
  platforms(QualityStrings.platforms),

  /// The app icons of every platform.
  appIcons(AppStrings.appIcons);

  const OverviewMeasureKind(
    this.label, {
    this.isQualitySource = false,
    this.isFailureAnIssue = false,
  });

  /// Whether a run that failed is a quality issue already, so it isn't
  /// told a second time.
  final bool isFailureAnIssue;

  /// Whether what fails here is a quality issue already, listed with the
  /// others, so the measure itself is never listed as worth a look.
  final bool isQualitySource;

  /// What the measure is called.
  final String label;
}
