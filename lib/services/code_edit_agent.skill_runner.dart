part of 'code_edit_agent.dart';

/// Runs one tool of the agent at a time, called by the model or by code,
/// telling the user each step.
class SkillRunner {
  /// Creates the runner telling the steps to [_hooks].
  const SkillRunner(this._hooks);

  final CodeEditHooks _hooks;

  /// Runs the one of [skills] called [name], reporting it to
  /// [CodeEditHooks.onStep]; failures, such as a tool the model wasn't
  /// given, come back as a failed result whose text tells the model, so
  /// it can correct itself.
  Future<SkillResult> run(
    List<AiSkill> skills,
    String name,
    Map<String, dynamic> arguments,
  ) async {
    report(skills, name, arguments);
    final skill = skills.where((s) => s.name == name).firstOrNull;
    if (skill == null) return SkillResult.failure('unknown tool $name');
    try {
      return SkillResult(await skill.run(arguments));
    } on FormatException catch (e) {
      return SkillResult.failure(e.message);
    } on FileSystemException catch (e) {
      return SkillResult.failure('${e.message} ${e.path ?? ''}');
    } on StateError catch (e) {
      return SkillResult.failure(e.message);
    } on FileChangedException catch (e) {
      return SkillResult.failure(e.message);
    }
  }

  /// Reports the call of the skill [name] with [arguments] to
  /// [CodeEditHooks.onStep], as one line starting with the skill's icon
  /// and naming what it works on.
  void report(
    List<AiSkill> skills,
    String name,
    Map<String, dynamic> arguments,
  ) {
    final icon =
        skills.where((skill) => skill.name == name).firstOrNull?.icon ??
        AiSkill.unknownIcon;
    final subject =
        arguments[DataKeys.name] ??
        arguments[DataKeys.path] ??
        arguments['text'] ??
        arguments[DataKeys.kind] ??
        arguments[DataKeys.word] ??
        arguments[DataKeys.platform] ??
        arguments['changes'] ??
        arguments['command'];
    final to =
        arguments[DataKeys.newPath] ??
        arguments[DataKeys.newName] ??
        arguments[DataKeys.correction];
    _hooks.onStep(
      subject == null
          ? '$icon $name'
          : '$icon $name $subject${to == null ? '' : ' → $to'}',
    );
  }
}
