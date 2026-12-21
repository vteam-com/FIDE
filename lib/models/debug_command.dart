import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/debug_state.dart';
import 'package:fide/models/debug_step.dart';
import 'package:fide/models/shortcut_help_entry.dart';
import 'package:material_ui/material_ui.dart';

/// What the debugger does to the app it debugs, as the debug toolbar's
/// buttons and the Run menu offer it.
enum DebugCommand {
  /// Resumes the paused app until the next breakpoint.
  resume(
    RunStrings.continueText,
    AppIcon.play,
    AppShortcut.debugResume,
    step: DebugStep.resume,
  ),

  /// Pauses the running app.
  pause(RunStrings.pause, Icons.pause_rounded, AppShortcut.debugPause),

  /// Runs the paused app to the next line, over the calls.
  stepOver(
    RunStrings.stepOver,
    Icons.redo_rounded,
    AppShortcut.debugStepOver,
    step: DebugStep.over,
  ),

  /// Runs the paused app into the call on its line.
  stepInto(
    RunStrings.stepInto,
    Icons.arrow_downward_rounded,
    AppShortcut.debugStepInto,
    step: DebugStep.into,
  ),

  /// Runs the paused app until its function returns.
  stepOut(
    RunStrings.stepOut,
    Icons.arrow_upward_rounded,
    AppShortcut.debugStepOut,
    step: DebugStep.out,
  );

  const DebugCommand(this.label, this.icon, this.shortcut, {this.step});

  /// Glyph of its button.
  final IconData icon;

  /// Its name, as its menu item reads.
  final String label;

  /// Keys running it.
  final SingleActivator shortcut;

  /// How it resumes the paused app; null for [pause].
  final DebugStep? step;

  /// Hover text of its button: its [label] and [shortcut].
  String get tooltip => ShortcutHelpEntry.tooltip(label, shortcut);

  /// Whether it applies to the app as [debug] says it is: [pause] while
  /// it runs, the others while it is paused.
  bool appliesTo(DebugState debug) =>
      step == null ? debug.status == DebugStatus.running : debug.isPaused;
}
