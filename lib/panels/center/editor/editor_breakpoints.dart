import 'package:code_forge/code_forge.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/widgets/status_tone_style.dart';
import 'package:material_ui/material_ui.dart';

/// The debugger's marks in an editor's code: a dot in the gutter on each
/// line holding a breakpoint, and the line the app is paused at, an arrow
/// in the gutter and a bar at the line's start.
class EditorBreakpoints {
  /// Creates the marks [_code] shows.
  EditorBreakpoints(this._code);

  /// What the id of each breakpoint's mark starts with, telling them from
  /// other gutter decorations.
  static const String _breakpointPrefix = 'breakpoint:';

  /// The id of the paused line's marks.
  static const String _pausedId = 'debug:paused';

  /// Above the coverage marks, the paused arrow above the breakpoints.
  static const int _breakpointPriority = 1;
  static const int _pausedPriority = 2;

  final CodeForgeController _code;

  /// The ids of the breakpoint marks shown.
  List<String> _shown = const [];

  /// What [showAfterFrame] was last asked to mark.
  Object? _asked;

  /// [show]s the marks after this frame when [lines], [pausedLine] or
  /// [colors] changed since the last call: CodeForge repaints as its
  /// marks change, which it can't while the editor builds; nothing once
  /// [isActive] says the editor is gone.
  void showAfterFrame(
    Set<int> lines, {
    required int? pausedLine,
    required ColorScheme colors,
    required bool Function() isActive,
  }) {
    final asked = (lines, pausedLine, colors);
    if (asked == _asked) return;
    _asked = asked;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (isActive()) show(lines, pausedLine: pausedLine, colors: colors);
    });
  }

  /// Marks the 1-based [lines] holding a breakpoint, and [pausedLine], the
  /// line the app is paused at when it is in this file, in [colors].
  void show(
    Set<int> lines, {
    required int? pausedLine,
    required ColorScheme colors,
  }) {
    _shown.forEach(_code.removeGutterDecoration);
    _code
      ..removeGutterDecoration(_pausedId)
      ..removeLineDecoration(_pausedId);
    final marks = [
      for (final line in lines)
        GutterDecoration(
          id: '$_breakpointPrefix$line',
          startLine: line - 1,
          endLine: line - 1,
          type: GutterDecorationType.icon,
          icon: AppIcon.breakpoint,
          color: StatusTone.error.readableIn(colors),
          priority: _breakpointPriority,
        ),
    ];
    _code.addGutterDecorations(marks);
    _shown = [for (final mark in marks) mark.id];
    if (pausedLine == null) return;
    final paused = StatusTone.warning.readableIn(colors);
    _code
      ..addGutterDecoration(
        GutterDecoration(
          id: _pausedId,
          startLine: pausedLine - 1,
          endLine: pausedLine - 1,
          type: GutterDecorationType.icon,
          icon: Icons.arrow_right_rounded,
          color: paused,
          priority: _pausedPriority,
        ),
      )
      ..addLineDecoration(
        LineDecoration(
          id: _pausedId,
          startLine: pausedLine - 1,
          endLine: pausedLine - 1,
          // A bar, not a tint: comments and strings, barely AA on the
          // editor's surface, would fall below it on any tint
          type: LineDecorationType.leftBorder,
          color: paused,
        ),
      );
  }
}
