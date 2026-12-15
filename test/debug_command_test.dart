import 'package:fide/models/debug_command.dart';
import 'package:fide/models/debug_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Pause applies while the app runs, the steps while it is paused', () {
    const running = DebugState(status: DebugStatus.running);
    const paused = DebugState(status: DebugStatus.paused);
    const detached = DebugState();

    expect(
      [
        for (final c in DebugCommand.values)
          if (c.appliesTo(running)) c,
      ],
      [DebugCommand.pause],
    );
    expect(
      [
        for (final c in DebugCommand.values)
          if (c.appliesTo(paused)) c,
      ],
      [
        DebugCommand.resume,
        DebugCommand.stepOver,
        DebugCommand.stepInto,
        DebugCommand.stepOut,
      ],
    );
    expect(DebugCommand.values.where((c) => c.appliesTo(detached)), isEmpty);
  });

  test('each command has its own shortcut, named in its tooltip', () {
    final shortcuts = {for (final c in DebugCommand.values) c.shortcut};
    expect(shortcuts, hasLength(DebugCommand.values.length));
    for (final command in DebugCommand.values) {
      expect(command.tooltip, startsWith('${command.label} ('));
    }
  });
}
