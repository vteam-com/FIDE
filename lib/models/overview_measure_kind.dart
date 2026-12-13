import 'package:fide/constants/app_strings.dart';

/// What one line of the project overview measures, each opening the view
/// or tab reviewing it in full.
enum OverviewMeasureKind {
  /// The quality score, reviewed in the Test tab's Quality view; while
  /// it needs attention, the ring and its issues tell it.
  quality(AppStrings.quality, isQualitySource: true),

  /// The code coverage of the last full test run.
  coverage(AppStrings.codeCoverage, isGauge: true),

  /// The spelling of the project's text.
  spelling(AppStrings.spelling, isGauge: true),

  /// The texts and colors reading at WCAG 2 level AA, a source of the
  /// quality, whose issue tells what fails.
  accessibility(AppStrings.accessibility, isGauge: true, isQualitySource: true),

  /// The translations of the project's texts.
  localization(AppStrings.localization, isGauge: true),

  /// The packages pub.dev has newer versions of.
  packages(AppStrings.packages),

  /// The platforms the project has an app for, and CocoaPods on Apple's.
  platforms(AppStrings.platforms),

  /// How fCheck layers the project's files, a source of the quality, whose
  /// issue tells what fails.
  architecture(AppStrings.architecture, isQualitySource: true),

  /// The app icons of every platform.
  appIcons(AppStrings.appIcons);

  const OverviewMeasureKind(
    this.label, {
    this.isGauge = false,
    this.isQualitySource = false,
  });

  /// Whether a measure of this kind with a score shows as a gauge beside
  /// the quality score.
  final bool isGauge;

  /// Whether what fails here is a quality issue already, listed with the
  /// others, so the measure itself is never listed as worth a look.
  final bool isQualitySource;

  /// What the measure is called.
  final String label;
}
