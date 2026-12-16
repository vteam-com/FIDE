import 'package:material_ui/material_ui.dart';

/// Builds [builder] with what [select] reads when [listenable] notifies,
/// rebuilding only when that value changes: one row among many following
/// a task's progress, such as a finding ticked off as its file is fixed,
/// rebuilds when its own state does, not at every file.
class ListenableSelector<T> extends StatefulWidget {
  /// Creates the widget [builder] builds from what [select] reads,
  /// following [listenable].
  const ListenableSelector({
    super.key,
    required this.listenable,
    required this.select,
    required this.builder,
  });

  /// Builds the widget from the value [select] read.
  final Widget Function(BuildContext context, T value) builder;

  /// Notifies when the value [select] reads may have changed.
  final Listenable listenable;

  /// Reads the value the widget shows; compared with `==`.
  final T Function() select;

  @override
  State<ListenableSelector<T>> createState() => _ListenableSelectorState<T>();
}

class _ListenableSelectorState<T> extends State<ListenableSelector<T>> {
  /// The value last read.
  late T _value = widget.select();

  @override
  void initState() {
    super.initState();
    widget.listenable.addListener(_onChanged);
  }

  @override
  void dispose() {
    widget.listenable.removeListener(_onChanged);
    super.dispose();
  }

  @override
  void didUpdateWidget(ListenableSelector<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.listenable != widget.listenable) {
      oldWidget.listenable.removeListener(_onChanged);
      widget.listenable.addListener(_onChanged);
    }
    _value = widget.select();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _value);

  /// Reads the value again, rebuilding when it changed.
  void _onChanged() {
    final value = widget.select();
    if (value != _value) setState(() => _value = value);
  }
}
