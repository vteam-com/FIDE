import 'package:fcheck/fcheck.dart' as fcheck;
import 'package:fide/constants/app_strings.dart';
import 'package:fide/dialogs/blocking_task_dialog.dart';
import 'package:fide/models/localization_data.dart';
import 'package:fide/models/repeated_string.dart';
import 'package:fide/panels/right/localization/repeated_strings_section.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/repeated_strings_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'widget_test_support.dart';

void main() {
  const root = '/project';
  const homeFile = '$root/lib/home.dart';
  const cartFile = '$root/lib/cart.dart';
  const homeLine = 3;
  const cartLine = 8;
  const templatePath = '$root/lib/l10n/app_en.arb';
  const okLine = 4;

  /// fCheck's finding of [value] at [line] of [file], used as [role].
  fcheck.HardcodedStringIssue place(
    String file,
    int line,
    String value, {
    fcheck.HardcodedStringRole role = fcheck.HardcodedStringRole.presentation,
  }) => fcheck.HardcodedStringIssue(
    filePath: file,
    lineNumber: line,
    value: value,
    site: fcheck.HardcodedStringSite(
      offset: line,
      length: value.length,
      textParts: [value],
      interpolations: const [],
      isWidgetOutput: true,
      role: role,
    ),
  );

  /// fCheck's analysis of a project, localizing or not.
  fcheck.ProjectMetrics metricsOf({bool usesLocalization = false}) =>
      fcheck.ProjectMetrics(
        totalFolders: 0,
        totalFiles: 0,
        totalDartFiles: 0,
        totalLinesOfCode: 0,
        totalCommentLines: 0,
        fileMetrics: const [],
        secretIssues: const [],
        hardcodedStringIssues: const [],
        magicNumberIssues: const [],
        sourceSortIssues: const [],
        layersIssues: const [],
        deadCodeIssues: const [],
        duplicateCodeIssues: const [],
        documentationIssues: const [],
        localizationIssues: const [],
        layersEdgeCount: 0,
        layersCount: 0,
        dependencyGraph: const {},
        projectName: 'app',
        version: '1.0.0',
        projectType: fcheck.ProjectType.flutter,
        usesLocalization: usesLocalization,
      );

  final cancel = RepeatedString(
    value: 'Cancel',
    places: [
      place(cartFile, cartLine, 'Cancel'),
      place(homeFile, homeLine, 'Cancel'),
    ],
  );
  final userId = RepeatedString(
    value: 'userId',
    places: [
      place(
        homeFile,
        homeLine,
        'userId',
        role: fcheck.HardcodedStringRole.data,
      ),
      place(
        homeFile,
        cartLine,
        'userId',
        role: fcheck.HardcodedStringRole.data,
      ),
    ],
  );

  /// Pumps the section of [repeated], the template ARB repeating
  /// [arbRepeats] when [template] is given, and opens it, as it starts
  /// closed; returns its provider container.
  Future<ProviderContainer> pump(
    WidgetTester tester, {
    List<RepeatedString> repeated = const [],
    Map<String, List<String>> arbRepeats = const {},
    ArbFile? template,
    bool usesLocalization = false,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          repeatedStringsProvider.overrideWithValue(repeated),
          arbRepeatsProvider.overrideWithValue(arbRepeats),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: RepeatedStringsSection(
                projectPath: root,
                metrics: metricsOf(usesLocalization: usesLocalization),
                arbTemplate: template,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Repeated Strings'));
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(
      tester.element(find.byType(RepeatedStringsSection)),
    );
  }

  testWidgets('says no string is repeated, offering no Share Strings', (
    tester,
  ) async {
    await pump(tester);

    expect(find.text('Repeated Strings'), findsOneWidget);
    expect(find.text('No string is written in several places'), findsOneWidget);
    expect(find.text(AppStrings.shareStrings), findsNothing);
  });

  testWidgets('lists each repeated text with how often and where, its places '
      'shown once opened and opening the file at a tap', (tester) async {
    final container = await pump(tester, repeated: [cancel]);

    expect(find.text(AppStrings.repeatedTexts), findsOneWidget);
    expect(find.text("'Cancel' · 2 places in 2 files"), findsOneWidget);
    expect(find.text(AppStrings.shareStrings), findsOneWidget);
    expect(find.text('lib/home.dart'), findsNothing);

    await tester.tap(find.text("'Cancel' · 2 places in 2 files"));
    await tester.pumpAndSettle();
    expect(find.text('lib/cart.dart'), findsOneWidget);
    expect(find.text('lib/home.dart'), findsOneWidget);

    await tester.tap(find.text('lib/home.dart'));
    await tester.pumpAndSettle();
    expect(container.read(selectedFileProvider)?.path, homeFile);

    await tester.tap(find.text("'Cancel' · 2 places in 2 files"));
    await tester.pumpAndSettle();
    expect(find.text('lib/home.dart'), findsNothing);
  });

  testWidgets('calls the repeated values data ids in a project that '
      'localizes', (tester) async {
    await pump(tester, repeated: [userId], usesLocalization: true);

    expect(find.text(AppStrings.repeatedDataIds), findsOneWidget);
    expect(find.text("'userId' · 2 places in 1 file"), findsOneWidget);
  });

  testWidgets('lists the English texts the template holds under several '
      'keys, each key a row of the template', (tester) async {
    final template = ArbFile(
      path: templatePath,
      languageCode: 'en',
      entries: const {},
      keyLines: const {'ok': okLine},
    );
    await pump(
      tester,
      template: template,
      arbRepeats: const {
        'OK': ['ok', 'okButton'],
      },
    );

    expect(
      find.text(
        'The same English text under several keys of app_en.arb: each key '
        'is translated apart.',
      ),
      findsOneWidget,
    );
    expect(find.text("'OK' · 2 keys"), findsOneWidget);
    expect(find.text('No string is written in several places'), findsNothing);
    // Only the hardcoded strings can be shared
    expect(find.text(AppStrings.shareStrings), findsNothing);

    await tester.tap(find.text("'OK' · 2 keys"));
    await tester.pumpAndSettle();
    expect(find.text('ok'), findsOneWidget);
    expect(find.text('okButton'), findsOneWidget);
  });

  testWidgets('leaves the template\'s repeats out without a template', (
    tester,
  ) async {
    await pump(
      tester,
      arbRepeats: const {
        'OK': ['ok', 'okButton'],
      },
    );

    expect(find.text("'OK' · 2 keys"), findsNothing);
    expect(find.text('No string is written in several places'), findsOneWidget);
  });

  testWidgets('Share Strings asks first, declining closing the dialog with '
      'nothing done', (tester) async {
    await pump(tester, repeated: [cancel, userId]);

    await tester.tap(find.text(AppStrings.shareStrings));
    await tester.pumpAndSettle();
    expect(find.byType(BlockingTaskDialog), findsOneWidget);
    expect(
      find.text(
        'Names 2 repeated strings once as constants (data ids in DataKeys, '
        'text in AppStrings) and refers to them in each place.',
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('Cancel').last);
    await tester.pumpAndSettle();
    expect(find.byType(BlockingTaskDialog), findsNothing);
  });

  testWidgets('Share Strings, once confirmed, runs in its dialog and shows '
      'how it went there, until Close', (tester) async {
    await pump(tester, repeated: [cancel]);

    await tester.tap(find.text(AppStrings.shareStrings));
    await tester.pumpAndSettle();
    // The dialog's confirmation, over the section's button
    await tester.tap(find.text(AppStrings.shareStrings).last);
    final failed = find.textContaining('Failed to share the strings');
    await settle(tester, until: () => failed.evaluate().isNotEmpty);
    // The project has no pubspec.yaml naming its package
    expect(failed, findsOneWidget);

    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.byType(BlockingTaskDialog), findsNothing);
  });
}
