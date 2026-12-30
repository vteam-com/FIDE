import 'package:fide/constants/constants.dart';
import 'package:fide/widgets/content_inset.dart';
import 'package:fide/widgets/row_outset.dart';
import 'package:material_ui/material_ui.dart';

/// A side panel's scrolling content: its sections stacked full width, one
/// section gap apart, inset by [AppPadding.panelSections] (inside the
/// scroll view, so content scrolls to the panel's edges).
class PanelScrollView extends StatelessWidget {
  /// Creates the scrolling stack of [children], each a section, all built
  /// at once.
  const PanelScrollView({super.key, required List<Widget> this.children})
    : sections = null,
      controller = null,
      inDialog = false;

  /// Creates the scrolling stack of [sections], each a list of builders of
  /// its rows, stacked without gaps; only the rows in view are built, for
  /// a list that may be long, such as a transcript or thousands of strings.
  /// [controller] scrolls it; [inDialog], it takes its content's height
  /// and no inset of its own, as the dialog around it pads its content.
  const PanelScrollView.builder({
    super.key,
    required List<List<WidgetBuilder>> this.sections,
    this.controller,
    this.inDialog = false,
  }) : children = null;

  /// The sections, top to bottom, built at once; null for [sections].
  final List<Widget>? children;

  /// Scrolls the lazy list; none when null.
  final ScrollController? controller;

  /// Whether the lazy list is a dialog's content: as tall as its content,
  /// not inset, the dialog padding it.
  final bool inDialog;

  /// The builders of each section's rows, top to bottom, built as they
  /// scroll into view; null for [children].
  final List<List<WidgetBuilder>>? sections;

  @override
  Widget build(BuildContext context) {
    final sections = this.sections;
    if (sections == null) {
      return SingleChildScrollView(
        padding: AppPadding.panelSections,
        child: ContentInset(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.sectionGap,
            children: children!,
          ),
        ),
      );
    }
    // Every row, the first of each section but the first one section gap
    // below the section above
    final rows = <WidgetBuilder>[];
    for (final section in sections.where((rows) => rows.isNotEmpty)) {
      final first = section.first;
      rows
        ..add(
          rows.isEmpty
              ? first
              : (context) => Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.sectionGap),
                  child: first(context),
                ),
        )
        ..addAll(section.skip(1));
    }
    Widget list(EdgeInsets padding) => ListView.builder(
      controller: controller,
      shrinkWrap: inDialog,
      padding: padding,
      itemCount: rows.length,
      itemBuilder: (context, index) => rows[index](context),
    );
    return inDialog
        ? RowOutset.list(listBuilder: list)
        : ContentInset(child: list(AppPadding.panelSections));
  }
}
