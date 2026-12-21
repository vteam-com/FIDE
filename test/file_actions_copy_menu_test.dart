import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/widget_services/file_actions.dart';
import 'package:flutter_test/flutter_test.dart';

import 'widget_test_support.dart';

void main() {
  testWidgets('the copies share one Copy button opening their menu', (
    tester,
  ) async {
    await pumpApp(
      tester,
      const FileActions(path: '/demo/lib/main.dart'),
      overrides: [currentProjectPathProvider.overrideWith((_) => '/demo')],
    );

    expect(find.byIcon(AppIcon.copy), findsOneWidget);
    expect(find.text(EditorStrings.copyFullPath), findsNothing);

    await tester.tap(find.byTooltip(AppStrings.copy));
    await tester.pumpAndSettle();

    expect(find.text(EditorStrings.copyFullPath), findsOneWidget);
    expect(find.text(EditorStrings.copyRelativePath), findsOneWidget);
    expect(find.text(EditorStrings.copyName), findsOneWidget);
  });
}
