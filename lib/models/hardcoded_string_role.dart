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
          label: LocalizationStrings.presentation,
          explanation: LocalizationStrings.weThinkUsersReadThese,
          aiInstruction: LocalizationStrings.aiLocalizeString,
        ),
        fcheck.HardcodedStringRole.data => (
          label: AppStrings.data,
          explanation: LocalizationStrings.dataStringsExplanation,
          aiInstruction: LocalizationStrings.aiMakeConstant,
        ),
        fcheck.HardcodedStringRole.fragment => (
          label: LocalizationStrings.fragments,
          explanation: LocalizationStrings.fragmentStringsExplanation,
          aiInstruction: LocalizationStrings.haveEachCallerPassOne,
        ),
        fcheck.HardcodedStringRole.unknown => (
          label: AppStrings.unknown,
          explanation: LocalizationStrings.unknownStringsExplanation,
          aiInstruction: LocalizationStrings.localizeItIfUsersRead,
        ),
      };
}
