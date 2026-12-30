import 'package:fide/constants/constants.dart';
import 'package:fide/widgets/content_inset.dart';
import 'package:fide/widgets/outlined_surface.dart';
import 'package:fide/widgets/section_header.dart';
import 'package:fide/widgets/split_pane_scope.dart';
import 'package:fide/widgets/surface_nesting.dart';
import 'package:fide/widgets/surface_padding.dart';
import 'package:material_ui/material_ui.dart';

/// A collapsible section drawn as one outlined card: a header band over its
/// content; stack sections with spacing between the cards. Heading a
/// `SplitPane.section` it is the pane instead: its [SectionHeader] heads
/// the pane, its content fills it, and collapsing it folds the pane, the
/// split owning the fold, open at first, [isExpanded] aside.
///
/// The panel owns its expansion: it starts as [isExpanded] and reports each
/// change to [onExpansionChanged], for callers that remember it.
class SectionPanel extends StatefulWidget {
  /// Creates a section titled [title], expanded at first when [isExpanded].
  const SectionPanel({
    super.key,
    required this.title,
    this.isExpanded = false,
    this.onExpansionChanged,
    this.rightWidget,
    this.child,
    this.builder,
    this.count,
    this.icon,
    this.isScrollable = false,
  }) : assert(child == null || builder == null);

  /// Builds the content each time the expanded section builds, instead of
  /// [child]: a collapsed section, or one never opened, builds none of
  /// it, for content costly to build such as a long list.
  final WidgetBuilder? builder;

  /// The content shown while the section is expanded.
  final Widget? child;

  /// Shown as a counter at the end of the header; none when null.
  final int? count;

  /// Glyph shown before [title], in the primary color; none when null.
  final IconData? icon;

  /// Whether the section starts expanded.
  final bool isExpanded;

  /// Whether the content scrolls itself, as a list does: as a pane of
  /// `SplitPanes` it then fills the pane rather than scrolling in it.
  final bool isScrollable;

  /// Called with the new expansion each time the header is tapped.
  final ValueChanged<bool>? onExpansionChanged;

  /// Shown at the end of the header, before [count], such as actions; in a
  /// narrow panel kept, as icons alone, after the count hides.
  final Widget? rightWidget;

  /// The section heading, shown in capitals.
  final String title;

  @override
  State<SectionPanel> createState() => _SectionPanelState();
}

class _SectionPanelState extends State<SectionPanel> {
  late bool _isExpanded = widget.isExpanded;

  @override
  void didUpdateWidget(SectionPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A caller opening the section, such as to reveal a row in it
    if (widget.isExpanded != oldWidget.isExpanded) {
      _isExpanded = widget.isExpanded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final builder = widget.builder;
    final content = builder == null ? widget.child : Builder(builder: builder);
    // Heading a pane, the split owns the fold
    final pane = SplitPaneScope.paneAt(context);
    final isExpanded = pane?.isExpanded ?? _isExpanded;
    final header = SectionHeader(
      title: widget.title,
      isExpanded: isExpanded,
      onTap: pane == null
          ? _toggle
          : () {
              pane.onToggle?.call();
              widget.onExpansionChanged?.call(!isExpanded);
            },
      rightWidget: widget.rightWidget,
      count: widget.count,
      icon: widget.icon,
    );
    final body = isExpanded ? content : null;

    // Heading a pane, it is the pane: its header heads it, edge to edge,
    // and its content fills the rest, scrolling there; folded, the pane
    // gives its room to the others
    if (pane != null) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          if (body != null)
            Flexible(
              child: SplitPaneScope.nested(
                child: ContentInset(
                  isInset: false,
                  child: widget.isScrollable
                      ? body
                      : SingleChildScrollView(child: body),
                ),
              ),
            ),
        ],
      );
    }

    // One outlined box per section: the filled header band and the content
    // share a rounded outline, so the content reads as the header's own and
    // nested sections show their depth by sitting inside their parent's
    // box, inset tighter there, as the parent's inset parts them already
    final inset = SurfaceNesting.isNested(context)
        ? AppPadding.nestedBox
        : AppPadding.panelSections;
    return OutlinedSurface(
      padding: SurfacePadding.none,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          if (body != null)
            Padding(
              padding: inset,
              child: ContentInset(child: body),
            ),
        ],
      ),
    );
  }

  /// Flips the expansion and reports it.
  void _toggle() {
    setState(() => _isExpanded = !_isExpanded);
    widget.onExpansionChanged?.call(_isExpanded);
  }
}
