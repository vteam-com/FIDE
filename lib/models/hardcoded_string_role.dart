import 'package:fcheck/fcheck.dart' as fcheck;
import 'package:fide/constants/app_strings.dart';

/// How FIDE presents a [fcheck.HardcodedStringRole] to the user and the AI.
extension HardcodedStringRoleText on fcheck.HardcodedStringRole {
  /// What the AI is asked to do with a string of this role.
  String get aiInstruction => _texts.aiInstruction;

  /// Why strings of this role get their fix, under the section title.
  String get explanation => _texts.explanation;

  /// The role's section title.
  String get label => _texts.label;

  /// The role's texts, written together per role.
  ({String label, String explanation, String aiInstruction}) get _texts =>
      switch (this) {
        fcheck.HardcodedStringRole.presentation => (
          label: 'Presentation',
          explanation:
              'We think users read these, so they should be translated.',
          aiInstruction: AppStrings.localizeItGettingABuildcontext,
        ),
        fcheck.HardcodedStringRole.data => (
          label: AppStrings.data,
          explanation: AppStrings.weThinkTheCodeCompares,
          aiInstruction: AppStrings.makeItAConstantOf,
        ),
        fcheck.HardcodedStringRole.fragment => (
          label: 'Fragments',
          explanation: AppStrings.weThinkTheseAreShown,
          aiInstruction:
              'have each caller pass one whole localized message instead',
        ),
        fcheck.HardcodedStringRole.unknown => (
          label: 'Unknown',
          explanation: AppStrings.weCouldNotTellHow,
          aiInstruction:
              'localize it if users read it, otherwise make it a constant',
        ),
      };
}
