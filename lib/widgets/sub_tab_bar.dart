import 'package:fide/constants/constants.dart';
import 'package:fide/models/sub_tab_view.dart';
import 'package:fide/widgets/badge_status.dart';
import 'package:fide/widgets/header_bar.dart';
import 'package:material_ui/material_ui.dart';

/// The strip atop a side panel showing one of several views of its
/// content: a tab per [values], showing its [SubTabView] icon and label
/// with its [count] beside it (hidden at zero), the [selected] one
/// underlined, and the panel's [actions] at the end, such as a `RefreshButton`. It takes the
/// place of a `PanelHeader`, the selected tab naming what is shown.
class SubTabBar<T extends SubTabView> extends StatefulWidget {
  /// Creates the tabs of [values], [selected] underlined.
  const SubTabBar({
    super.key,
    required this.values,
    required this.selected,
    required this.onSelected,
    this.count,
    this.actions = const [],
  });

  /// Buttons at the end of the strip.
  final List<Widget> actions;

  /// Pending items of a value, flagged beside its label; none when null.
  final int Function(T value)? count;

  /// Called with the value picked.
  final ValueChanged<T> onSelected;

  /// The value underlined.
  final T selected;

  /// The views, in display order.
  final List<T> values;

  @override
  State<SubTabBar<T>> createState() => _SubTabBarState<T>();
}

class _SubTabBarState<T extends SubTabView> extends State<SubTabBar<T>>
    with SingleTickerProviderStateMixin {
  late final TabController _controller = TabController(
    length: widget.values.length,
    initialIndex: widget.values.indexOf(widget.selected),
    vsync: this,
  );
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(SubTabBar<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    final index = widget.values.indexOf(widget.selected);
    if (index != _controller.index) _controller.animateTo(index);
  }

  @override
  Widget build(BuildContext context) {
    return HeaderBar(
      child: Row(
        spacing: AppSpacing.tiny,
        children: [
          Expanded(
            child: TabBar(
              controller: _controller,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              dividerHeight: 0,
              onTap: (index) => widget.onSelected(widget.values[index]),
              tabs: [for (final value in widget.values) _tabOf(value)],
            ),
          ),
          ...widget.actions,
        ],
      ),
    );
  }

  /// The tab of [value]: its glyph, label and count.
  Widget _tabOf(T value) {
    final count = widget.count?.call(value) ?? 0;
    return Tab(
      height: AppSize.subTabHeight,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.medium,
        children: [
          Icon(value.icon, size: AppIconSize.small),
          Text(value.label),
          if (count > 0) BadgeStatus.warning(text: '$count'),
        ],
      ),
    );
  }
}
