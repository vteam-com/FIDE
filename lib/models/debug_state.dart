import 'package:fide/models/debug_frame.dart';
import 'package:fide/models/debug_variable.dart';
import 'package:fide/models/source_location.dart';

/// Where the debugger stands with the app it debugs.
enum DebugStatus {
  /// No app is debugged.
  detached,

  /// The app runs.
  running,

  /// The app is paused, at a breakpoint, an exception or on request.
  paused,
}

/// What the debugger shows: an immutable value, replaced on each change.
class DebugState {
  /// Creates the state of a debugger [status], debugging the app action
  /// [runId] runs, paused for [pauseReason] at [frames], [selectedFrame]
  /// shown, with its [variables], the [children] of the objects opened,
  /// and the [watches] evaluated there.
  const DebugState({
    this.status = DebugStatus.detached,
    this.runId,
    this.pauseReason,
    this.frames = const [],
    this.selectedFrame = 0,
    this.variables = const [],
    this.children = const {},
    this.watches = const {},
  });

  /// The fields, elements or entries of each object opened, by its id.
  final Map<String, List<DebugVariable>> children;

  /// The paused app's stack, the innermost frame first; empty while it
  /// runs.
  final List<DebugFrame> frames;

  /// Whether the app is paused.
  bool get isPaused => status == DebugStatus.paused;

  /// Whether an app is debugged.
  bool get isAttached => status != DebugStatus.detached;

  /// Why the app paused, such as `Breakpoint`; null while it runs.
  final String? pauseReason;

  /// The id of the action running the app debugged; null when detached.
  final String? runId;

  /// The index in [frames] of the frame shown.
  final int selectedFrame;

  /// Where the frame shown is, the line the editor marks; null while the
  /// app runs or when its file is unknown.
  SourceLocation? get shownLocation =>
      frames.elementAtOrNull(selectedFrame)?.location;

  /// The status the debugger is in.
  final DebugStatus status;

  /// The variables of the frame shown.
  final List<DebugVariable> variables;

  /// The value of each watch expression in the frame shown, by
  /// expression.
  final Map<String, DebugVariable> watches;

  /// This state with the values given replacing its own.
  DebugState copyWith({
    DebugStatus? status,
    String? pauseReason,
    List<DebugFrame>? frames,
    int? selectedFrame,
    List<DebugVariable>? variables,
    Map<String, List<DebugVariable>>? children,
    Map<String, DebugVariable>? watches,
  }) => DebugState(
    status: status ?? this.status,
    runId: runId,
    pauseReason: pauseReason ?? this.pauseReason,
    frames: frames ?? this.frames,
    selectedFrame: selectedFrame ?? this.selectedFrame,
    variables: variables ?? this.variables,
    children: children ?? this.children,
    watches: watches ?? this.watches,
  );

  /// The state of app action [runId] running, nothing paused.
  DebugState running() => DebugState(status: DebugStatus.running, runId: runId);
}
