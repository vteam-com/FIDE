import 'package:fide/constants/constants.dart';
import 'package:fide/models/action_status.dart';
import 'package:fide/theme/app_theme.dart';
import 'package:fide/widgets/action_time.dart';
import 'package:fide/widgets/bullet_list.dart';
import 'package:fide/widgets/optional_tooltip.dart';
import 'package:fide/widgets/outlined_surface.dart';
import 'package:fide/widgets/panel_action.dart';
import 'package:fide/widgets/status_tone_style.dart';
import 'package:fide/widgets/surface_padding.dart';
import 'package:fide/widgets/task_button.dart';
import 'package:fide/widgets/tree_branch.dart';
import 'package:fide/widgets/tree_indent.dart';
import 'package:material_ui/material_ui.dart';

/// Panel actions as one tree row each ([TreeBranch.toggled]): its chevron
/// and status-aware icon, its title, its time ([ActionTime]) and a round
/// run (or stop) button, the row filled while it runs; the chevron opens
/// what the action does. Every action stays one click away and shows its
/// own status.
class ActionList extends StatelessWidget {
  /// Creates the list of [actions].
  const ActionList({super.key, required this.actions});

  /// The actions, in display order.
  final List<PanelAction> actions;

  @override
  Widget build(BuildContext context) {
    return OutlinedSurface(
      padding: SurfacePadding.dense,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final action in actions)
            _ActionRow(key: ValueKey(action.id), action: action),
        ],
      ),
    );
  }
}

/// One action of an [ActionList].
class _ActionRow extends StatefulWidget {
  /// Creates the row of [action].
  const _ActionRow({super.key, required this.action});

  /// The action shown.
  final PanelAction action;

  @override
  State<_ActionRow> createState() => _ActionRowState();
}

class _ActionRowState extends State<_ActionRow> {
  /// Whether the details are shown.
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final action = widget.action;
    return TreeBranch.toggled(
      name: action.title,
      isCode: false,
      icon: _buildLeading(context),
      highlighted: action.isRunning,
      isExpanded: _expanded,
      onToggle: _toggle,
      trailing: [
        ActionTime(
          status: action.status,
          timing: action.timing,
          expected: action.expected,
        ),
      ],
      actions: [_buildRunButton()],
      children: [
        TreeIndent(
          child: Padding(
            padding: AppPadding.listItem,
            child: BulletList(action.details),
          ),
        ),
      ],
    );
  }

  /// The result's mark once finished, otherwise the action's own icon: the
  /// row's tint and the ring around its button already mark a run in
  /// progress.
  Widget _buildLeading(BuildContext context) {
    final action = widget.action;
    final tone = action.status.resultTone;
    final colorScheme = Theme.of(context).colorScheme;
    final icon = Icon(
      tone?.icon ?? action.icon,
      color: AppTheme.readable(tone?.color ?? colorScheme.primary, colorScheme),
    );
    return OptionalTooltip(message: action.status.resultLabel, child: icon);
  }

  /// Runs the action, or stops it while it runs.
  Widget _buildRunButton() {
    final action = widget.action;
    return TaskButton(
      icon: Icons.play_arrow_rounded,
      tooltip: '${action.title}: ${action.description}',
      stopTooltip: 'Stop ${action.title}',
      running: action.isRunning,
      live: action.status.isLive,
      onRun: action.onRun,
      onStop: action.onStop,
    );
  }

  /// Shows or hides the details.
  void _toggle() => setState(() => _expanded = !_expanded);
}
