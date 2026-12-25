import 'package:fide/panels/center/terminal_panel.dart';
import 'package:fide/providers/terminal_providers.dart';
import 'package:fide/services/terminal_session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:xterm/xterm.dart';

import 'fake_pty.dart';
import 'widget_test_support.dart';

void main() {
  testWidgets('takes the focus when it opens, from the editor holding it', (
    tester,
  ) async {
    final showTerminal = ValueNotifier(false);
    await pumpApp(
      tester,
      ValueListenableBuilder(
        valueListenable: showTerminal,
        builder: (_, show, _) => Column(
          children: [
            // The editor, holding the focus first
            const TextField(autofocus: true),
            if (show) const Expanded(child: TerminalPanel()),
          ],
        ),
      ),
      overrides: [
        terminalSessionProvider.overrideWith(
          (ref) => TerminalSession(
            spawn: (options) async => FakePty(options),
            environment: () async => const {},
          ),
        ),
      ],
    );
    await tester.pump();
    expect(tester.testTextInput.isVisible, isTrue);

    showTerminal.value = true;
    await tester.pump();
    await tester.pump();

    final terminal = tester.widget<TerminalView>(find.byType(TerminalView));
    expect(terminal.focusNode?.hasFocus, isTrue);
  });
}
