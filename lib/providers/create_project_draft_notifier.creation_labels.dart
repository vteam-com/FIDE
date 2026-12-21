part of 'create_project_draft_notifier.dart';

/// The wording of the new-project wizard's progress list: what each
/// [CreationStep] says while pending and once it has a [CreationReport].
abstract final class CreationLabels {
  /// Start of the line of a failed AI service.
  static const String _aiFailedPrefix = ProjectStrings.aiCodeGenerationFailed;

  /// What each pending step says.
  static const Map<CreationStep, String> _pending = {
    CreationStep.validate:
        ProjectStrings.validatingSettingsAndCheckingDependencies,
    CreationStep.flutterCreate: ProjectStrings.creatingFlutterProject,
    CreationStep.localization: AppStrings.settingUpLocalization,
    CreationStep.codegen: ProjectStrings.generatingInitialCodeStructure,
    CreationStep.gitInit: ProjectStrings.initializingGitRepository,
    CreationStep.verification: ProjectStrings.finalVerificationAndCleanup,
  };

  /// What each outcome says, apart from the ones carrying a detail.
  static const Map<CreationOutcome, String> _outcomes = {
    CreationOutcome.validated: ProjectStrings.dependenciesValidatedSuccessfully,
    CreationOutcome.flutterCreated:
        ProjectStrings.flutterProjectCreatedSuccessfully,
    CreationOutcome.localizationSkipped: ProjectStrings.localizationSkipped,
    CreationOutcome.localized: ProjectStrings.localizationSetupCompleted,
    CreationOutcome.aiNotUsed: ProjectStrings.aiNotAvailableUsingDefault,
    CreationOutcome.aiGenerated:
        ProjectStrings.aiGeneratedProjectFilesCompleted,
    CreationOutcome.aiTimedOut: ProjectStrings.aiGenerationTimedOut,
    CreationOutcome.aiFailedUsingDefaults:
        ProjectStrings.aiCodeGenerationFailedUsing,
    CreationOutcome.gitSkipped: ProjectStrings.gitNotAvailableSkipped,
    CreationOutcome.gitInitialized: ProjectStrings.gitRepositoryInitialized,
    CreationOutcome.gitFailed: ProjectStrings.gitInitializationFailed,
    CreationOutcome.verified:
        ProjectStrings.projectVerificationCompletedSuccessfully,
  };

  /// The progress list before creation starts: every step pending.
  static List<LoadingAction> initialActions() => [
    for (final step in CreationStep.values)
      LoadingAction(step.number, pending(step), LoadingStatus.pending),
  ];

  /// What [step] says while it hasn't ended.
  static String pending(CreationStep step) => _pending[step]!;

  /// What [report] says.
  static String of(CreationReport report) => switch (report.outcome) {
    CreationOutcome.error => '${AppStrings.errorPrefix}${report.detail}',
    CreationOutcome.aiFailed => '$_aiFailedPrefix${report.detail}',
    final outcome => _outcomes[outcome]!,
  };
}
