import 'package:fide/providers/panel_actions.dart';
import 'package:fide/providers/panel_tab.dart';
import 'package:fide/providers/settable.dart';
import 'package:fide/providers/side_panel.dart';
import 'package:fide/widgets/panel_tab_header.dart';
import 'package:fide/widgets/panel_tab_spec.dart';
import 'package:fide/widgets/panel_tabs.dart';
import 'package:fide/widgets/svg_icon.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// A side panel's tabs, the left one's and the right one's alike: one
/// header per spec of [tabs] and its content under it, showing the tab
/// [selected] holds. Tapping a tab selects it; tapping the selected one
/// again expands or contracts the panel.
class SidePanelTabs<T extends PanelTab> extends ConsumerStatefulWidget {
  /// Creates the tabs of [side].
  const SidePanelTabs({
    super.key,
    required this.side,
    required this.tabs,
    required this.selected,
  });

  /// The tab showing, which menus and shortcuts select too.
  final SettableProvider<T> selected;

  /// The panel the tabs belong to.
  final SidePanel side;

  /// The tabs, in display order.
  final List<PanelTabSpec<T>> tabs;

  @override
  ConsumerState<SidePanelTabs<T>> createState() => _SidePanelTabsState<T>();
}

class _SidePanelTabsState<T extends PanelTab>
    extends ConsumerState<SidePanelTabs<T>>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController = TabController(
    length: widget.tabs.length,
    initialIndex: _indexOf(ref.read(widget.selected)),
    vsync: this,
  );

  /// The tabs' headers and pages, built once per list of tabs, so a
  /// rebuild hands the tab bar and its view the same widgets and nothing
  /// under them rebuilds.
  late _TabWidgets _built = _TabWidgets.of(widget.tabs);

  @override
  void didUpdateWidget(covariant SidePanelTabs<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.tabs, widget.tabs)) {
      _built = _TabWidgets.of(widget.tabs);
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Show the tab the provider selects, such as one a menu opened
    ref.listen<T>(widget.selected, (_, next) {
      final index = _indexOf(next);
      if (_tabController.index != index) _tabController.animateTo(index);
    });

    return PanelTabs(
      controller: _tabController,
      onTap: (index) =>
          ref.read(widget.selected.notifier).set(widget.tabs[index].tab),
      onReselect: () => togglePanelExpanded(ref.read, widget.side),
      tabs: _built.headers,
      children: _built.pages,
    );
  }

  /// Where [tab] is in the tab bar.
  int _indexOf(T tab) => widget.tabs.indexWhere((spec) => spec.tab == tab);
}

/// The headers and pages of a side panel's tabs, built once.
class _TabWidgets {
  /// Builds the header and the page of each spec of [tabs].
  _TabWidgets.of(List<PanelTabSpec<PanelTab>> tabs)
    : headers = [for (final spec in tabs) _SpecTabHeader(spec)],
      pages = [for (final spec in tabs) spec.build()];

  /// One header per tab, each watching its own flags.
  final List<Widget> headers;

  /// One page per tab, in [headers] order.
  final List<Widget> pages;
}

/// A tab's header, watching its badge, dot and ring itself, so a flag
/// flipping rebuilds that header alone, never the panel under the tabs.
class _SpecTabHeader extends ConsumerWidget {
  /// Creates the header of [spec]'s tab.
  _SpecTabHeader(this.spec) : super(key: spec.tab.key);

  /// The tab whose header this is.
  final PanelTabSpec<PanelTab> spec;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PanelTabHeader(
      tooltip: spec.tab.tooltip,
      badgeCount: spec.badgeCount(ref),
      busy: spec.isBusy(ref),
      dot: spec.hasDot(ref),
      icon: _glyph(spec.tab),
    );
  }

  /// [tab]'s icon: its SVG tinted to the tab color, or its Material icon.
  static Widget _glyph(PanelTab tab) {
    final svgAsset = tab.svgAsset;
    return svgAsset == null ? Icon(tab.icon) : SvgIcon(svgAsset);
  }
}
