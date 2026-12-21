import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/quick_fix.dart';
import 'package:fide/services/code_edit_agent.dart';
import 'package:fide/widgets/bullet_list.dart';
import 'package:fide/widgets/panel_scroll_view.dart';
import 'package:fide/widgets/section_panel.dart';
import 'package:material_ui/material_ui.dart';

/// The AI tab's Tools view: every tool FIDE offers the local model, as
/// the model reads it (name, description and parameters), those reading
/// the project apart from those changing it, then the words a request
/// names a quick fix with, as only those fixes are offered.
class AiToolsView extends StatelessWidget {
  /// Creates the view listing [catalog].
  const AiToolsView(this.catalog, {super.key});

  /// The tools listed.
  final SkillCatalog catalog;

  @override
  Widget build(BuildContext context) {
    return SelectionArea(
      child: PanelScrollView(
        children: [
          Text(
            AiStrings.fideGivesTheLocalModel,
            style: AppTextStyle.secondary(context),
          ),
          _section(
            AiStrings.questionsAndChanges,
            Icons.visibility_outlined,
            catalog.reading,
          ),
          _section(
            AiStrings.changesOnly,
            Icons.edit_outlined,
            catalog.changing,
          ),
          SectionPanel(
            title: AiStrings.quickFixes,
            icon: AppIcon.fix,
            count: QuickFix.values.length,
            child: BulletList([
              for (final fix in QuickFix.values)
                AiStrings.fixLabelFixNameWhenTheRequestSays(
                  fix.label,
                  fix.name,
                  fix.topics.join(', '),
                ),
            ]),
          ),
        ],
      ),
    );
  }

  /// One tool: its icon and name, what it does and its parameters.
  Widget _entry(AiSkill skill) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: AppSpacing.tiny,
    children: [
      Text('${skill.icon} ${skill.name}', style: AppTextStyle.code),
      Text(skill.description, style: AppTextStyle.body),
      BulletList([
        for (final MapEntry(key: name, value: about)
            in skill.parameters.entries)
          '$name: $about',
        for (final MapEntry(key: name, value: about)
            in skill.optionalParameters.entries)
          AiStrings.nameOptionalAbout(name, about),
      ]),
    ],
  );

  /// A section titled [title] listing [skills].
  Widget _section(String title, IconData icon, List<AiSkill> skills) =>
      SectionPanel(
        title: title,
        isExpanded: true,
        icon: icon,
        count: skills.length,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.large,
          children: [for (final skill in skills) _entry(skill)],
        ),
      );
}
