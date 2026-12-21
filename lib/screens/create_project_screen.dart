import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/create_project_step.dart';
import 'package:fide/providers/create_project_draft_notifier.dart';
import 'package:fide/screens/create_project_step1.dart';
import 'package:fide/screens/create_project_step2.dart';
import 'package:fide/screens/create_project_step3.dart';
import 'package:fide/widgets/button_wrap.dart';
import 'package:fide/widgets/centered_scroll_view.dart';
import 'package:fide/widgets/loading_placeholder.dart';
import 'package:fide/widgets/page_header.dart';
import 'package:fide/widgets/path_text.dart';
import 'package:fide/widgets/primary_button.dart';
import 'package:fide/widgets/screen_scaffold.dart';
import 'package:fide/widgets/secondary_button.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The new-project wizard: shows the current step of
/// [createProjectDraftProvider] between the title and the Cancel and
/// Next / Create / Open buttons.
class CreateProjectScreen extends ConsumerStatefulWidget {
  /// Parent folder offered when no default is configured.
  final String? initialDirectory;

  /// Leaves the wizard without creating anything.
  final VoidCallback onCancel;

  /// Opens the created project, given its path.
  final void Function(String) onOpenProject;

  /// Creates the wizard.
  const CreateProjectScreen({
    super.key,
    this.initialDirectory,
    required this.onOpenProject,
    required this.onCancel,
  });

  @override
  ConsumerState<CreateProjectScreen> createState() =>
      _CreateProjectScreenState();
}

class _CreateProjectScreenState extends ConsumerState<CreateProjectScreen> {
  @override
  void initState() {
    super.initState();
    // After the first build: providers can't change while widgets build
    Future.microtask(() {
      if (!mounted) return;
      ref
          .read(createProjectDraftProvider.notifier)
          .resolveParentDirectory(widget.initialDirectory);
    });
  }

  @override
  Widget build(BuildContext context) {
    final draft = ref.watch(createProjectDraftProvider);
    if (draft.parentDirectory == null) {
      // The same backdrop as the steps, while the default folder is read
      return const Scaffold(body: ScreenScaffold(child: LoadingPlaceholder()));
    }
    final projectPath = draft.projectPath;
    final notifier = ref.read(createProjectDraftProvider.notifier);
    final (label, onPressed) = switch (draft.step) {
      CreateProjectStep.nameAndFolder => (
        ProjectStrings.next,
        draft.canLeaveDetails ? notifier.next : null,
      ),
      CreateProjectStep.localization => (AppStrings.create, notifier.next),
      CreateProjectStep.creating => (
        ProjectStrings.open,
        draft.created && projectPath != null
            ? () => widget.onOpenProject(projectPath)
            : null,
      ),
    };

    return Scaffold(
      body: ScreenScaffold(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PageHeader(
              title: ProjectStrings.newFlutterProject,
              subWidget: projectPath != null
                  ? PathText(
                      projectPath,
                      selectable: true,
                      style: AppTextStyle.body,
                    )
                  : null,
            ),
            const SizedBox(height: AppSpacing.huge),
            Expanded(child: _stepContent(draft.step)),
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xxLarge),
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: ButtonWrap(
                  children: [
                    SecondaryButton(
                      onPressed: widget.onCancel,
                      label: AppStrings.cancel,
                    ),
                    PrimaryButton(onPressed: onPressed, label: label),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The page of [step], scrolling within the wizard's width.
  static Widget _stepContent(CreateProjectStep step) {
    return CenteredScrollView(
      maxWidth: AppSize.contentWidth,
      child: switch (step) {
        CreateProjectStep.nameAndFolder => const CreateProjectStep1(),
        CreateProjectStep.localization => const CreateProjectStep2(),
        CreateProjectStep.creating => const CreateProjectStep3(),
      },
    );
  }
}
