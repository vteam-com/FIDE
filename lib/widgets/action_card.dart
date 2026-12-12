import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/widgets/ai_button.dart';
import 'package:fide/widgets/bullet_list.dart';
import 'package:fide/widgets/fix_action.dart';
import 'package:fide/widgets/primary_button.dart';
import 'package:fide/widgets/section_panel.dart';
import 'package:material_ui/material_ui.dart';

/// A card offering one task: a [title], what it does, the steps it takes
/// and the button that starts it; a [SectionPanel], so it reads as every
/// other titled box of the app.
class ActionCard extends StatelessWidget {
  /// Creates a card titled [title].
  const ActionCard({
    super.key,
    required this.title,
    this.icon,
    this.description,
    this.steps = const [],
    this.child,
    this.action,
  });

  /// Creates the card of a fix FIDE's code makes, titled [title], saying
  /// what it does in [description] and [steps], started by a
  /// [PrimaryButton] labeled [label] calling [onPressed], both under the
  /// fix glyph.
  ActionCard.fix({
    super.key,
    required this.title,
    required String label,
    required VoidCallback? onPressed,
    this.description,
    this.steps = const [],
  }) : icon = AppIcon.fix,
       child = null,
       action = PrimaryButton(
         icon: AppIcon.fix,
         label: label,
         onPressed: onPressed,
       );

  /// Creates the card of a finding, titled [title] under [icon], with
  /// [description]: its [fixes] as buttons, disabled while [isRunning], or
  /// when there is none, why ([noFix]) and Fix with AI calling
  /// [onFixWithAi], when given; then its [details], such as where it is.
  ActionCard.finding({
    super.key,
    required IconData this.icon,
    required this.title,
    required List<FixAction> fixes,
    required bool isRunning,
    required List<Widget> details,
    this.description,
    String? noFix,
    VoidCallback? onFixWithAi,
  }) : steps = const [],
       action = fixes.isEmpty
           ? (onFixWithAi == null
                 ? null
                 : AiButton(
                     label: AppStrings.fixWithAi,
                     onPressed: onFixWithAi,
                     besideQuickFix: false,
                   ))
           : Wrap(
               spacing: AppSpacing.medium,
               runSpacing: AppSpacing.medium,
               children: [
                 for (final fix in fixes) fix.button(isRunning: isRunning),
               ],
             ),
       child = Builder(
         builder: (context) => Column(
           crossAxisAlignment: CrossAxisAlignment.start,
           spacing: AppSpacing.medium,
           children: [
             if (fixes.isEmpty && noFix != null)
               Text(noFix, style: AppTextStyle.secondary(context)),
             ...details,
           ],
         ),
       );

  /// Button that starts the task, aligned to the end of the card.
  final Widget? action;

  /// Extra content shown under the steps, such as the current state.
  final Widget? child;

  /// What the task does.
  final String? description;

  /// Glyph shown before [title], in the primary color.
  final IconData? icon;

  /// What the task will do, one line each.
  final List<String> steps;

  /// The task's name.
  final String title;

  @override
  Widget build(BuildContext context) {
    final description = this.description;
    final child = this.child;
    final action = this.action;
    return SectionPanel(
      title: title,
      icon: icon,
      isExpanded: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.medium,
        children: [
          if (description != null) Text(description, style: AppTextStyle.body),
          if (steps.isNotEmpty) BulletList(steps),
          ?child,
          if (action != null)
            Align(alignment: Alignment.centerRight, child: action),
        ],
      ),
    );
  }
}
