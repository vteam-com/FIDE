import 'package:fide/models/ollama_step.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/providers/ollama_status_notifier.dart';
import 'package:fide/widget_services/ollama_setup_action.dart';
import 'package:fide/widgets/status_indicator.dart';
import 'package:fide/widgets/tool_status_row.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(Widget child) => MaterialApp(home: Scaffold(body: child));

/// Ollama installed but not running.
class _NotRunning extends OllamaStatusNotifier {
  @override
  Future<OllamaStep> build() async => OllamaStep.notRunning;
}

void main() {
  testWidgets('a missing tool offers Install, a found one its version', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        Column(
          children: [
            ToolStatusRow.required(
              name: 'Git',
              available: false,
              version: null,
              installInstructions: 'brew install git',
            ),
            ToolStatusRow.required(
              name: 'Flutter SDK',
              available: true,
              version: '3.40.0',
              installInstructions: '',
            ),
          ],
        ),
      ),
    );
    expect(find.text('Git: Not Found'), findsOneWidget);
    expect(find.text('Flutter SDK: 3.40.0'), findsOneWidget);
    expect(find.text('Install'), findsOneWidget);

    await tester.tap(find.text('Install'));
    await tester.pumpAndSettle();
    expect(find.text('brew install git'), findsOneWidget);
  });

  testWidgets('Ollama reads as a tool status, its fix as the action', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [ollamaStatusProvider.overrideWith(_NotRunning.new)],
        child: _app(const OllamaSetupAction()),
      ),
    );
    await tester.pumpAndSettle();
    final row = tester.widget<ToolStatusRow>(find.byType(ToolStatusRow));
    expect(row.tone, StatusTone.warning);
    expect(row.label, OllamaStep.notRunning.message);
    expect(find.byType(StatusIndicator), findsOneWidget);
    expect(find.text(OllamaStep.notRunning.actionLabel!), findsOneWidget);
  });
}
