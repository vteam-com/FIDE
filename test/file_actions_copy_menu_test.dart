import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/widget_services/file_actions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('the copies share one Copy button opening their menu', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [currentProjectPathProvider.overrideWith((_) => '/demo')],
        child: const MaterialApp(
          home: Scaffold(body: FileActions(path: '/demo/lib/main.dart')),
        ),
      ),
    );

    expect(find.byIcon(AppIcon.copy), findsOneWidget);
    expect(find.text(AppStrings.copyFullPath), findsNothing);

    await tester.tap(find.byTooltip(AppStrings.copy));
    await tester.pumpAndSettle();

    expect(find.text(AppStrings.copyFullPath), findsOneWidget);
    expect(find.text(AppStrings.copyRelativePath), findsOneWidget);
    expect(find.text(AppStrings.copyName), findsOneWidget);
  });
}
