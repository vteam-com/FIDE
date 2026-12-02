part of 'repeated_settings_review.dart';

/// The ways a widget's settings repeat, each with the fix it calls for.
enum RepeatedSettingsFindingKind {
  /// The same widget built with the same settings in several files.
  clone(
    'Same settings',
    AppStrings.builtWithTheSameSettings,
    noFix: AppStrings.noAutomaticFixItsCode,
    aiTask: AppStrings.extractOneSharedWidgetUnder,
  ),

  /// The same widget built alike except for one setting.
  drift(
    'Drifted copies',
    AppStrings.builtAlikeExceptForOne,
    noFix: 'No automatic fix: which value is right is yours to choose.',
    aiTask: AppStrings.decideWhichValueIsRight,
  ),

  /// One setting given the same value by every use of a widget.
  sameEverywhere(
    'Same value everywhere',
    AppStrings.everyUsePassesTheSame,
    noFix: 'No automatic fix yet: do as suggested.',
    aiTask: AppStrings.makeThisValueTheDefault,
  ),

  /// A number equal to a constant the project defines.
  literal(
    'Numbers matching a constant',
    'A number written where a constant of the project has that value.',
    noFix: 'No automatic fix: no constant names this setting.',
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
