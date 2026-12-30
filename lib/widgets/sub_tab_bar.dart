import 'dart:math' as math;

import 'package:fide/constants/constants.dart';
import 'package:fide/models/sub_tab_view.dart';
import 'package:fide/widgets/container_counter.dart';
import 'package:fide/widgets/header_bar.dart';
import 'package:material_ui/material_ui.dart';

/// The strip atop a side panel showing one of several views of its
/// content: a tab per [values], showing its [SubTabView] icon and label
/// with its [count] beside it (hidden at zero), the [selected] one
/// underlined, and the panel's [actions] at the end, such as a
/// `RefreshButton`, the selected tab naming what is shown.
///
/// Every tab stays in sight in a narrow panel: they drop their glyphs,
/// then the labels of those not selected, kept as tooltips.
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

  /// Gap between a tab's glyph, label and count.
  static const double _gap = AppSpacing.medium;

  /// How far a tab's content is from its neighbor's, at each side.
  static const EdgeInsets _tabInset = AppPadding.chipLabel;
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
            // Measured in the style the selected tab draws its label
            child: DefaultTextStyle(
              style: Theme.of(context).textTheme.titleSmall!
                  .merge(AppTextStyle.captionStrong),
              child: LayoutBuilder(
                builder: (context, constraints) => TabBar(
                  controller: _controller,
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  labelPadding: _tabInset,
                  dividerHeight: 0,
                  onTap: (index) => widget.onSelected(widget.values[index]),
                  tabs: _tabs(context, constraints.maxWidth),
                ),
              ),
            ),
          ),
          ...widget.actions,
        ],
      ),
    );
  }

  /// The pending items of [value], 0 when none are counted.
  int _countOf(T value) => widget.count?.call(value) ?? 0;

  /// The tab of [value]: its glyph, its label, at most [labelWidth] wide,
  /// and its count.
  Widget _tabOf(
    T value, {
    bool showsGlyph = true,
    bool showsLabel = true,
    double labelWidth = double.infinity,
  }) {
    final count = _countOf(value);
    return Tab(
      height: AppSize.subTabHeight,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: _gap,
        children: [
          if (showsGlyph)
            Icon(
              value.icon,
              size: AppIconSize.small,
              semanticLabel: showsLabel ? null : value.label,
            ),
          if (showsLabel)
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: labelWidth),
              child: Text(
                value.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          if (count > 0) ContainerCounter.pending(count: count),
        ],
      ),
    );
  }

  /// The tabs fitting [width]: every glyph and label when there is room,
  /// else the labels alone, else the label of the selected tab, ellipsized
  /// if it must, among the others' glyphs, so no tab is ever out of sight.
  List<Widget> _tabs(BuildContext context, double width) {
    final values = widget.values;
    double total(double Function(T value) widthOf) =>
        values.fold(0, (sum, value) => sum + widthOf(value));

    final labels = {
      for (final value in values)
        value: AppTextStyle.widthOf(
          context,
          value.label,
          AppTextStyle.captionStrong,
        ),
    };
    double around(T value) {
      final count = _countOf(value);
      return _tabInset.horizontal +
          (count > 0
              ? _gap + ContainerCounter.pendingWidthOf(context, count)
              : 0);
    }

    const glyph = AppIconSize.small;
    if (total((v) => around(v) + glyph + _gap + labels[v]!) <= width) {
      return [for (final value in values) _tabOf(value)];
    }
    if (total((v) => around(v) + labels[v]!) <= width) {
      return [for (final value in values) _tabOf(value, showsGlyph: false)];
    }
    final room = width - total((v) => around(v) + glyph) - _gap;
    return [
      for (final value in values)
        Tooltip(
          message: value.label,
          child: _tabOf(
            value,
            showsLabel: value == widget.selected,
            labelWidth: math.max(room, AppSize.compactControl),
          ),
        ),
    ];
  }
}
