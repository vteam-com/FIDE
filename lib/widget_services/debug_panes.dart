import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/flutter_platform.dart';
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
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The debugger's panes of the platform the Run & Debug tab shows, as
/// each platform debugs its own app: while its app is debugged, Call Stack
/// (why it paused in its header) and Variables of the frame shown; always,
/// Watch, evaluated in its app, and Breakpoints, both kept per project and
/// set in every app debugged, so they are set up before a run.
abstract final class DebugPanes {
  static const String _callStackTitle = 'Call Stack';
  static const String _variablesTitle = 'Variables';
  static const String _watchTitle = 'Watch';
  static const String _breakpointsTitle = 'Breakpoints';

  /// The panes of [platform], Call Stack and Variables only when its app
  /// [isAttached].
  static List<SplitPane> of(
    FlutterPlatform platform, {
    required bool isAttached,
  }) => [
    if (isAttached) ...[
      SplitPane.section(_callStackTitle, _CallStackPane(platform)),
      SplitPane.section(_variablesTitle, _VariablesPane(platform)),
    ],
    SplitPane.section(
      _watchTitle,
      SectionPanel(
        title: _watchTitle,
        child: DebugWatchList(platform: platform),
      ),
    ),
    const SplitPane.section(_breakpointsTitle, _BreakpointsPane()),
  ];
}

/// The stack of [platform]'s paused app, why it paused in its header.
class _CallStackPane extends ConsumerWidget {
  const _CallStackPane(this.platform);

  /// The platform whose app is debugged.
  final FlutterPlatform platform;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final debug = ref.watch(debuggerProvider(platform));
    final reason = debug.pauseReason;
    return SectionPanel(
      title: DebugPanes._callStackTitle,
      count: debug.isPaused ? debug.frames.length : null,
      rightWidget: reason == null
          ? null
          : Text(reason, style: AppTextStyle.secondary(context)),
      child: debug.isPaused
          ? DebugCallStack(platform: platform)
          : const EmptyLabel(AppStrings.debugNotPaused),
    );
  }
}

/// The variables of the frame shown of [platform]'s paused app.
class _VariablesPane extends ConsumerWidget {
  const _VariablesPane(this.platform);

  /// The platform whose app is debugged.
  final FlutterPlatform platform;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final debug = ref.watch(debuggerProvider(platform));
    return SectionPanel(
      title: DebugPanes._variablesTitle,
      child: debug.isPaused
          ? DebugVariableTree(
              // A tree per frame, so one's open rows never show another's
              key: ValueKey((platform, debug.selectedFrame)),
              platform: platform,
              variables: debug.variables,
            )
          : const EmptyLabel(AppStrings.debugNotPaused),
    );
  }
}

/// The project's breakpoints, with Remove All.
class _BreakpointsPane extends ConsumerWidget {
  const _BreakpointsPane();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final breakpoints = ref.watch(breakpointsProvider);
    return SectionPanel(
      title: DebugPanes._breakpointsTitle,
      count: breakpoints.count,
      rightWidget: breakpoints.isEmpty
          ? null
          : CompactTextButton(
              icon: AppIcon.remove,
              label: 'Remove All',
              onPressed: ref.read(breakpointsProvider.notifier).clear,
            ),
      child: breakpoints.isEmpty
          ? const EmptyLabel(AppStrings.noBreakpoints)
          : const DebugBreakpointList(),
    );
  }
}
