import 'package:fide/models/breakpoints.dart';
import 'package:fide/models/debug_event.dart';
import 'package:fide/models/debug_frame.dart';
import 'package:fide/models/debug_step.dart';
import 'package:fide/models/debug_variable.dart';

/// A connection to the app debugged: its breakpoints, pauses, steps and
/// what a paused frame holds. Paths are absolute, lines 1-based.
abstract interface class DebugSession {
  /// What the app does: its pauses and resumes; done once it exits.
  Stream<DebugEvent> get events;

  /// Closes the connection, leaving the app running.
  Future<void> dispose();

  /// The value of [expression] in frame [frameIndex] of the app paused,
  /// or why it has none.
  Future<DebugVariable> evaluate(int frameIndex, String expression);

  /// The fields, elements or entries of the object [objectId].
  Future<List<DebugVariable>> children(String objectId);

  /// The paused app's stack, the innermost frame first.
  Future<List<DebugFrame>> frames();

  /// Pauses the app.
  Future<void> pause();

  /// Resumes the paused app, by [step].
  Future<void> resume(DebugStep step);

  /// Makes [breakpoints] the app's, in every isolate, those it starts
  /// later too.
  Future<void> setBreakpoints(Breakpoints breakpoints);

  /// The variables of frame [frameIndex] of the app paused.
  Future<List<DebugVariable>> variables(int frameIndex);
}
