import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/providers/breakpoints_notifier.dart';
import 'package:fide/providers/debugger_notifier.dart';
import 'package:fide/providers/performance_notifier.dart';
import 'package:fide/providers/watch_expressions_notifier.dart';
import 'package:fide/providers/widget_inspector_notifier.dart';
import 'package:fide/widget_services/debug_breakpoint_list.dart';
import 'package:fide/widget_services/debug_call_stack.dart';
import 'package:fide/widget_services/debug_variable_tree.dart';
import 'package:fide/widget_services/debug_watch_list.dart';
import 'package:fide/widget_services/performance_view.dart';
import 'package:fide/widget_services/widget_details_view.dart';
import 'package:fide/widget_services/widget_tree_view.dart';
import 'package:fide/widgets/compact_icon_button.dart';
import 'package:fide/widgets/compact_text_button.dart';
import 'package:fide/widgets/compact_toggle_button.dart';
import 'package:fide/widgets/empty_label.dart';
import 'package:fide/widgets/header_actions.dart';
import 'package:fide/widgets/refresh_button.dart';
import 'package:fide/widgets/section_panel.dart';
import 'package:fide/widgets/split_pane.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The debugger's panes of the platform the Run & Debug tab shows, as
/// each platform debugs its own app: while its app is debugged or
/// profiled, its Performance; while it is debugged, its
/// widget inspector's Widgets and Widget Details, then Call Stack
/// (why it paused in its header) and Variables of the frame shown; always,
/// Watch, evaluated in its app, and Breakpoints, both kept per project and
/// set in every app debugged, so they are set up before a run.
abstract final class DebugPanes {
  static const String _callStackTitle = RunStrings.callStack;
  static const String _variablesTitle = RunStrings.variables;
  static const String _watchTitle = RunStrings.watch;
  static const String _breakpointsTitle = RunStrings.breakpoints;
  static const String _performanceTitle = RunStrings.performance;
  static const String _widgetsTitle = AppStrings.widgets;
  static const String _widgetDetailsTitle = RunStrings.widgetDetails;

  /// The panes of [platform], Call Stack and Variables only when its app
  /// [isAttached], Performance once it [isMeasured], debugged or profiled.
  static List<SplitPane> of(
    FlutterPlatform platform, {
    required bool isAttached,
    required bool isMeasured,
  }) => [
    if (isMeasured)
      SplitPane.section(_performanceTitle, _PerformancePane(platform)),
    if (isAttached) ...[
      SplitPane.section(_widgetsTitle, _WidgetsPane(platform)),
      SplitPane.section(
        _widgetDetailsTitle,
        SectionPanel(
          title: _widgetDetailsTitle,
          child: WidgetDetailsView(platform: platform),
        ),
      ),
      SplitPane.section(_callStackTitle, _CallStackPane(platform)),
      SplitPane.section(_variablesTitle, _VariablesPane(platform)),
    ],
    SplitPane.section(_watchTitle, _WatchPane(platform)),
    const SplitPane.section(_breakpointsTitle, _BreakpointsPane()),
  ];
}

/// The widgets of [platform]'s app the project's code creates, with the
/// app's Select Widget Mode and Refresh in its header.
class _WidgetsPane extends ConsumerWidget {
  const _WidgetsPane(this.platform);

  /// The platform whose app is inspected.
  final FlutterPlatform platform;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = widgetInspectorProvider(platform);
    final (isLoading, isSelecting) = ref.watch(
      provider.select(
        (inspector) => (inspector.isLoading, inspector.isSelecting),
      ),
    );
    final inspector = ref.read(provider.notifier);
    return SectionPanel(
      title: DebugPanes._widgetsTitle,
      isScrollable: true,
      rightWidget: HeaderActions(
        children: [
          CompactToggleButton(
            icon: AppIcon.selectWidget,
            tooltip: RunStrings.selectWidgetMode,
            isOn: isSelecting,
            onChanged: (on) => inspector.setSelectMode(on: on),
          ),
          RefreshButton(
            busy: isLoading,
            onPressed: isLoading ? null : inspector.refresh,
          ),
        ],
      ),
      child: WidgetTreeView(platform: platform),
    );
  }
}

/// The frames of [platform]'s app, recorded once Record Frames, in the
/// header, is on.
class _PerformancePane extends StatelessWidget {
  const _PerformancePane(this.platform);

  /// The platform whose app is measured.
  final FlutterPlatform platform;

  @override
  Widget build(BuildContext context) => SectionPanel(
    title: DebugPanes._performanceTitle,
    isScrollable: true,
    rightWidget: _FrameActions(platform),
    child: PerformanceView(platform: platform),
  );
}

/// Record Frames and Clear Frames of [platform]'s app, apart from the
/// frames, which change several times a second.
class _FrameActions extends ConsumerWidget {
  const _FrameActions(this.platform);

  /// The platform whose app is measured.
  final FlutterPlatform platform;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = performanceProvider(platform);
    final isRecording = ref.watch(provider.select((app) => app.isRecording));
    final hasFrames = ref.watch(
      provider.select((app) => app.frames.isNotEmpty),
    );
    return HeaderActions(
      children: [
        CompactToggleButton(
          icon: AppIcon.record,
          tooltip: RunStrings.recordFrames,
          isOn: isRecording,
          onChanged: (on) => ref.read(provider.notifier).setRecording(on: on),
        ),
        CompactIconButton(
          icon: AppIcon.clear,
          tooltip: RunStrings.clearFrames,
          onPressed: hasFrames ? ref.read(provider.notifier).clear : null,
        ),
      ],
    );
  }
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
          : const EmptyLabel(RunStrings.debugNotPaused),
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
          : const EmptyLabel(RunStrings.debugNotPaused),
    );
  }
}

/// The project's watch expressions, evaluated in [platform]'s app.
class _WatchPane extends ConsumerWidget {
  const _WatchPane(this.platform);

  /// The platform whose app evaluates the expressions.
  final FlutterPlatform platform;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SectionPanel(
    title: DebugPanes._watchTitle,
    count: ref.watch(watchExpressionsProvider.select((all) => all.length)),
    child: DebugWatchList(platform: platform),
  );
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
              label: RunStrings.removeAll,
              onPressed: ref.read(breakpointsProvider.notifier).clear,
            ),
      child: breakpoints.isEmpty
          ? const EmptyLabel(RunStrings.noBreakpoints)
          : const DebugBreakpointList(),
    );
  }
}
