part of 'code_edit_agent.dart';

/// What a skill the model called gave back: the [text] the model reads,
/// and whether the skill [failed], so the agent needn't read it from the
/// text.
class SkillResult {
  /// A skill's result [text], which succeeded.
  const SkillResult(this.text) : failed = false;

  /// A failure the model is told about as `Error: ` then [reason], so it
  /// can correct its call.
  const SkillResult.failure(String reason)
    : text = '$errorPrefix$reason',
      failed = true;

  /// Starts the text of a failed result, as the model reads it.
  static const String errorPrefix = AppStrings.errorPrefix;

  /// What the model reads.
  final String text;

  /// Whether the skill failed, changing nothing.
  final bool failed;
}
