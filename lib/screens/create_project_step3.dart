import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/widget_services/loading_actions_progress.dart';
import 'package:fide/widgets/step_header.dart';
import 'package:material_ui/material_ui.dart';

/// The wizard's last step: the project being created and each creation
/// step's progress.
class CreateProjectStep3 extends StatelessWidget {
  /// Creates the step.
  const CreateProjectStep3({super.key});

  /// Position of this step in the wizard.
  static const int _stepNumber = 3;

  @override
  Widget build(BuildContext context) {
    // The title shows the project's folder
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.xxLarge,
      children: [
        StepHeader(
          number: _stepNumber,
          title: ProjectStrings.creatingTheProject,
        ),
        LoadingActionsProgress(
          failureMessage: ProjectStrings.projectCreationFailedPleaseCheck,
        ),
      ],
    );
  }
}
