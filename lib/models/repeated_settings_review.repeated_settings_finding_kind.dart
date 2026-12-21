part of 'repeated_settings_review.dart';

/// The ways a widget's settings repeat, each with the fix it calls for.
enum RepeatedSettingsFindingKind {
  /// The same widget built with the same settings in several files.
  clone(
    AnalyzerStrings.sameSettingsLabel,
    AnalyzerStrings.sameSettings,
    noFix: AnalyzerStrings.sameSettingsNoFix,
    aiTask: AnalyzerStrings.aiExtractSharedWidget,
  ),

  /// The same widget built alike except for one setting.
  drift(
    AnalyzerStrings.driftedCopies,
    AnalyzerStrings.driftedSettings,
    noFix: AnalyzerStrings.noAutomaticFixWhichValue,
    aiTask: AnalyzerStrings.aiFixDrift,
  ),

  /// One setting given the same value by every use of a widget.
  sameEverywhere(
    AnalyzerStrings.sameValueEverywhereLabel,
    AnalyzerStrings.sameValueEverywhere,
    noFix: AnalyzerStrings.noAutomaticFixYetDo,
    aiTask: AnalyzerStrings.aiMakeDefault,
  ),

  /// A number equal to a constant the project defines.
  literal(
    AnalyzerStrings.numbersMatchingAConstant,
    AnalyzerStrings.aNumberWrittenWhereA,
    noFix: AnalyzerStrings.noAutomaticFixNoConstant,
    aiTask: 'Use the constant of the project for this number in every place.',
  );

  const RepeatedSettingsFindingKind(
    this.label,
    this.description, {
    required this.noFix,
    required this.aiTask,
  });

  /// What the AI is asked to do about a finding of this kind.
  final String aiTask;

  /// Why a finding of this kind has no fix code can make.
  final String noFix;

  /// What the fix is, for the user.
  final String description;

  /// The kind's name, for the user.
  final String label;
}
