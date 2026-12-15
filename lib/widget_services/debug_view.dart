import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/providers/breakpoints_notifier.dart';
import 'package:fide/providers/debugger_notifier.dart';
import 'package:fide/widget_services/debug_breakpoint_list.dart';
import 'package:fide/widget_services/debug_call_stack.dart';
import 'package:fide/widget_services/debug_variable_tree.dart';
import 'package:fide/widget_services/debug_watch_list.dart';
import 'package:fide/widgets/compact_text_button.dart';
import 'package:fide/widgets/empty_label.dart';
import 'package:fide/widgets/section_panel.dart';
import 'package:fide/widgets/split_pane.dart';
import 'package:fide/widgets/split_panes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The Run & Debug tab's Debug view: the app debugged split into panes,
/// Call Stack (why it paused in its header), Variables of the frame
/// shown, Watch and Breakpoints; the last two are kept per project, so
/// they show and change whether or not an app is debugged.
class DebugView extends ConsumerWidget {
  /// Creates the view.
  const DebugView({super.key});

  /// Names the split, so its shares are kept apart.
  static const String _splitId = 'debug';

  static const String _callStackTitle = 'Call Stack';
  static const String _variablesTitle = 'Variables';
  static const String _watchTitle = 'Watch';
  static const String _breakpointsTitle = 'Breakpoints';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final debug = ref.watch(debuggerProvider);
    final breakpoints = ref.watch(breakpointsProvider);
    final notPaused = EmptyLabel(
      debug.isAttached ? AppStrings.debugNotPaused : AppStrings.debugNotRunning,
    );
    return SplitPanes(
      id: _splitId,
      panes: [
        _pane(
          _callStackTitle,
          debug.isPaused ? const DebugCallStack() : notPaused,
          count: debug.isPaused ? debug.frames.length : null,
          rightWidget: debug.pauseReason == null
              ? null
              : Text(
                  debug.pauseReason!,
                  style: AppTextStyle.secondary(context),
                ),
        ),
        _pane(
          _variablesTitle,
          debug.isPaused
              ? DebugVariableTree(
                  // A tree per frame, so one's open rows never show another's
                  key: ValueKey(debug.selectedFrame),
                  variables: debug.variables,
                )
              : notPaused,
        ),
        _pane(_watchTitle, const DebugWatchList()),
        _pane(
          _breakpointsTitle,
          breakpoints.isEmpty
              ? const EmptyLabel(AppStrings.noBreakpoints)
              : const DebugBreakpointList(),
          count: breakpoints.count,
          rightWidget: breakpoints.isEmpty
              ? null
              : CompactTextButton(
                  icon: AppIcon.remove,
                  label: 'Remove All',
                  onPressed: ref.read(breakpointsProvider.notifier).clear,
                ),
        ),
      ],
    );
  }

  /// The pane [title] heads, showing [child], its [count] and
  /// [rightWidget] in its header.
  static SplitPane _pane(
    String title,
    Widget child, {
    int? count,
    Widget? rightWidget,
  }) => SplitPane.section(
    title,
    SectionPanel(
      title: title,
      count: count,
      rightWidget: rightWidget,
      child: child,
    ),
  );
}
