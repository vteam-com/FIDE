import 'package:fide/constants/app_strings.dart';

part 'ai_action.ai_context.dart';

/// What the AI panel asks the model to do with the prompt: each action
/// says what it sends with the prompt, how the model is told to handle
/// it and whether the agent edits the files, so a new action is one entry.
enum AiAction {
  /// Free-form prompt: a request to change the code edits the files, any
  /// other prompt is answered, the selected file as context.
  ask(
    AppStrings.askAi,
    AiStrings.askMeAnythingAboutYour,
    editsFiles: true,
    editsOnlyWhenAsked: true,
    context: AiContext.selectedFile,
  ),

  /// Fix the errors of the last failed build, or the pasted ones; a
  /// thinking model reasons first, as tracing errors to their cause needs
  /// it.
  fixBuild(
    AiStrings.fixBuild,
    AiStrings.sendToFixTheLast,
    editsFiles: true,
    think: true,
    context: AiContext.buildErrors,
    instruction: AiStrings.aiFixBuildInstruction,
  ),

  /// Review the duplicate code fcheck finds in the project.
  dryReview(
    AiStrings.dRYReview,
    AiStrings.sendToReviewDuplicatedCode,
    think: true,
    context: AiContext.duplicates,
    instruction: AiStrings.aiReviewDuplicates,
  ),

  /// Review fcheck's largest and most coupled code against SOLID.
  solidReview(
    AiStrings.sOLID,
    AiStrings.sendToReviewTheDesign,
    think: true,
    context: AiContext.design,
    instruction: AiStrings.aiReviewSolid,
  );

  /// Menu label.
  final String label;

  /// Placeholder for the prompt field.
  final String hint;

  /// Whether the action changes the project's files itself when a project
  /// is open and the model can call tools.
  final bool editsFiles;

  /// Whether the action edits only prompts asking for a change, as
  /// `PromptIntent.asksForChange` reads them, and answers the others,
  /// reading the project's code without changing it.
  final bool editsOnlyWhenAsked;

  /// Whether a thinking model reasons before answering, for actions
  /// needing judgment.
  final bool think;

  /// What is sent with the prompt.
  final AiContext context;

  /// What the model is told to do; empty when the prompt says it.
  final String instruction;

  const AiAction(
    this.label,
    this.hint, {
    this.editsFiles = false,
    this.editsOnlyWhenAsked = false,
    this.think = false,
    required this.context,
    this.instruction = '',
  });

  /// Whether the action reviews the project from fcheck's analysis, which
  /// it sends as context so no prompt is needed.
  bool get isReview => context.isReview;
}
