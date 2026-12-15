import 'dart:async';

import 'package:fide/constants/constants.dart';
import 'package:fide/models/breakpoints.dart';
import 'package:fide/models/file_extension.dart';
import 'package:fide/providers/open_documents_notifier.dart';
import 'package:fide/providers/project_persisted_notifier.dart';
import 'package:fide/providers/provider_read.dart';
import 'package:fide/providers/ui_state_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Adds a breakpoint at the editor's caret line, or removes the one
/// there, as the Run menu's Toggle Breakpoint does; nothing unless a
/// Dart file shows.
void toggleBreakpointAtCaret(ProviderRead read) {
  final path = read(activeFilePathProvider);
  if (path == null || fileExtensionOf(path) != FileExtension.dart) return;
  unawaited(
    read(breakpointsProvider.notifier)
        .toggle(path, read(editorCursorLineProvider)),
  );
}

/// The open project's breakpoints; see [BreakpointsNotifier].
final breakpointsProvider = NotifierProvider<BreakpointsNotifier, Breakpoints>(
  BreakpointsNotifier.new,
);

/// The lines the debugger pauses at, set from the editor's gutter, its
/// Run menu item or the Run & Debug tab, kept per project, so they
/// outlast a run and the next launch.
class BreakpointsNotifier extends ProjectPersistedNotifier<Breakpoints> {
  /// Starts with none, then those saved for the current project.
  BreakpointsNotifier()
    : super(const Breakpoints(), PrefKeys.breakpointsPrefix);

  /// Removes every breakpoint.
  Future<void> clear() => persistChange((_) => const Breakpoints());

  @override
  Breakpoints fromJson(Object? json) => Breakpoints.fromJson(json);

  /// Removes the breakpoint at 1-based [line] of the file at [path].
  Future<void> remove(String path, int line) =>
      persistChange((breakpoints) => breakpoints.without(path, line));

  @override
  Object? toJson(Breakpoints value) => value.toJson();

  /// Adds a breakpoint at 1-based [line] of the file at [path], or
  /// removes the one there.
  Future<void> toggle(String path, int line) =>
      persistChange((breakpoints) => breakpoints.toggled(path, line));
}
