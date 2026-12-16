import 'package:fide/constants/constants.dart';
import 'package:fide/models/debug_variable.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/models/set_toggle.dart';
import 'package:fide/providers/debugger_notifier.dart';
import 'package:fide/widgets/tree_branch.dart';
import 'package:fide/widgets/tree_row.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The rows of [variables] of [platform]'s paused app, each
/// `name: value`, one holding fields, elements or entries opening on them,
/// read from its debugger as it opens; [actionsOf] gives a top row its
/// buttons.
class DebugVariableTree extends ConsumerStatefulWidget {
  /// Creates the tree of [variables].
  const DebugVariableTree({
    super.key,
    required this.platform,
    required this.variables,
    this.actionsOf,
  });

  /// The platform whose app is paused.
  final FlutterPlatform platform;

  /// The buttons acting on a top row, such as removing a watch
  /// expression; none when null.
  final List<Widget> Function(DebugVariable variable)? actionsOf;

  /// The top rows.
  final List<DebugVariable> variables;

  @override
  ConsumerState<DebugVariableTree> createState() => _DebugVariableTreeState();
}

class _DebugVariableTreeState extends ConsumerState<DebugVariableTree> {
  /// The rows opened, by their path of names from the top.
  final Set<String> _open = {};

  /// Separates the names of a row's path.
  static const String _pathSeparator = '/';

  @override
  Widget build(BuildContext context) {
    final children = ref.watch(
      debuggerProvider(widget.platform).select((d) => d.children),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final variable in widget.variables)
          _rowOf(
            variable,
            variable.name,
            children,
            actions: widget.actionsOf?.call(variable) ?? const [],
          ),
      ],
    );
  }

  /// The row of [variable] at [path], opening on its [children] once read.
  Widget _rowOf(
    DebugVariable variable,
    String path,
    Map<String, List<DebugVariable>> children, {
    List<Widget> actions = const [],
  }) {
    final label = '${variable.name}: ${variable.value}';
    final childrenId = variable.childrenId;
    if (childrenId == null) {
      return TreeRow(
        icon: const SizedBox.square(dimension: AppIconSize.small),
        name: label,
        nameStyle: AppTextStyle.code,
        note: variable.value,
        actions: actions,
      );
    }
    final isOpen = _open.contains(path);
    return TreeBranch.toggled(
      name: label,
      isExpanded: isOpen,
      onToggle: () => _toggle(path, childrenId),
      actions: actions,
      children: () => [
        for (final child in children[childrenId] ?? const <DebugVariable>[])
          _rowOf(child, '$path$_pathSeparator${child.name}', children),
      ],
    );
  }

  /// Opens or closes the row at [path], reading the fields of the object
  /// [childrenId] it opens on.
  void _toggle(String path, String childrenId) {
    setState(() => _open.toggle(path));
    if (_open.contains(path)) {
      ref.read(debuggerProvider(widget.platform).notifier).expand(childrenId);
    }
  }
}
