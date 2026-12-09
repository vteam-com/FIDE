import 'package:fide/constants/constants.dart';
import 'package:fide/widgets/container_counter.dart';
import 'package:fide/widgets/expansion_chevron.dart';
import 'package:fide/widgets/icon_only_labels.dart';
import 'package:fide/widgets/priority_row.dart';
import 'package:fide/widgets/section_title.dart';
import 'package:fide/widgets/surface_header_band.dart';
import 'package:fide/widgets/truncated_text.dart';
import 'package:material_ui/material_ui.dart';

/// The header band of a collapsible section, the same whether the section
/// is a box or a pane of `SplitPanes`: its chevron, [icon] and [title],
/// then [rightWidget] and [count]; tapping it calls [onTap].
class SectionHeader extends StatelessWidget {
  /// Creates the header of a section titled [title].
  const SectionHeader({
    super.key,
    required this.title,
    required this.isExpanded,
    required this.onTap,
    this.rightWidget,
    this.count,
    this.icon,
  });

  /// Shown as a counter at the end of the header; none when null.
  final int? count;

  /// Glyph shown before [title], in the primary color; none when null.
  final IconData? icon;

  /// Whether the chevron shows the section expanded.
  final bool isExpanded;

  /// Called when the header is tapped.
  final VoidCallback onTap;

  /// Shown at the end of the header, before [count], such as actions; in a
  /// narrow panel kept, as icons alone, after the count hides.
  final Widget? rightWidget;

  /// The section heading.
  final String title;

  @override
  Widget build(BuildContext context) {
    final rightWidget = this.rightWidget;
    final count = this.count;
    final extras = [
      ?rightWidget,
      if (count != null) ContainerCounter(count: count),
    ];
    final trailing = extras.isEmpty
        ? null
        : Row(
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpacing.tiny,
            children: extras,
          );
    return InkWell(
      onTap: onTap,
      child: SurfaceHeaderBand(
        // In a narrow panel the title keeps its room: the actions drop
        // their labels, then the count hides; the actions stay within
        // reach, the title ellipsizing for them
        child: PriorityRow(
          spacing: AppSpacing.tiny,
          leading: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpacing.medium,
            children: [
              ExpansionChevron(isExpanded: isExpanded),
              if (icon case final icon?)
                Icon(
                  icon,
                  size: AppIconSize.medium,
                  color: Theme.of(context).colorScheme.primary,
                ),
            ],
          ),
          // A section's heading style, kept on one line
          title: TruncatedText(title, style: SectionTitle.style),
          trailing: trailing,
          compactTrailing: trailing == null
              ? null
              : IconOnlyLabels(child: trailing),
          essentialTrailing: rightWidget == null
              ? null
              : IconOnlyLabels(child: rightWidget),
        ),
      ),
    );
  }
}
