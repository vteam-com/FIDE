import 'dart:async';

import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/analyzer_review.dart';
import 'package:fide/models/code_category.dart';
import 'package:fide/models/repeated_settings_review.dart';
import 'package:fide/models/file_layout_review.dart';
import 'package:fide/models/import_graph.dart';
import 'package:fide/models/source_fix.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/panels/right/analyzer_panel.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/reference_finder_provider.dart';
import 'package:fide/providers/repeated_settings_review_provider.dart';
import 'package:fide/providers/view_dialog_review_provider.dart';
import 'package:fide/models/view_dialog_review.dart';
import 'package:fide/providers/file_layout_review_provider.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/providers/ui_state_providers.dart';
import 'package:fide/services/file_mover.dart';
import 'package:fide/theme/app_theme.dart';
import 'package:fide/widgets/busy_bar.dart';
import 'package:fide/widgets/code_category_icon.dart';
import 'package:fide/widgets/section_title.dart';
import 'package:fide/widgets/task_button.dart';
import 'package:fide/widgets/task_ring.dart';
import 'package:fide/widgets/tree_row.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_code_formatter.dart';
import 'fake_file_content_reader.dart';
import 'open_project_helper.dart';
import 'widget_test_support.dart';

/// An `Icon` whose color drifted between a view and a widget.
const RepeatedSettingsReview _review = RepeatedSettingsReview(
  widgetCount: 12,
  fileCount: 3,
  findings: [
    RepeatedSettingsFinding(
      kind: RepeatedSettingsFindingKind.drift,
      widget: 'Icon',
      setting: 'color',
      variants: [
        RepeatedSettingsVariant('AppTheme.readable(color, colorScheme)', [
          RepeatedSettingsLocation(
            SourceLocation('lib/ui/status_screen.dart', 41),
            className: 'StatusScreen',
            isInView: true,
          ),
        ]),
        RepeatedSettingsVariant('color ?? colorScheme.primary', [
          RepeatedSettingsLocation(
            SourceLocation('lib/widgets/menu_row.dart', 56),
            className: 'MenuRow',
          ),
        ]),
      ],
    ),
  ],
);

/// A number with a constant to use instead, in `lib/a.dart`.
const RepeatedSettingsReview _numberReview = RepeatedSettingsReview(
  widgetCount: 1,
  fileCount: 1,
  findings: [
    RepeatedSettingsFinding(
      kind: RepeatedSettingsFindingKind.literal,
      widget: '32',
      variants: [
        RepeatedSettingsVariant('32', [
          RepeatedSettingsLocation(SourceLocation('lib/a.dart', 1)),
        ]),
      ],
      suggestion: 'Use AppIconSize.large',
      fixes: [
        SourceFix('Use AppIconSize.large', [
          SourceEdit('lib/a.dart', _numberOffset, '32', 'AppIconSize.large'),
        ]),
      ],
    ),
  ],
);

/// A number whose constant lives in `lib/b.dart`, which imports
/// `lib/a.dart`: using it there would make the two import each other.
const RepeatedSettingsReview _cycleReview = RepeatedSettingsReview(
  widgetCount: 1,
  fileCount: 2,
  packageName: 'demo',
  graph: ImportGraph({
    'lib/a.dart': {},
    'lib/b.dart': {'lib/a.dart'},
  }),
  findings: [
    RepeatedSettingsFinding(
      kind: RepeatedSettingsFindingKind.literal,
      widget: '32',
      variants: [
        RepeatedSettingsVariant('32', [
          RepeatedSettingsLocation(SourceLocation('lib/a.dart', 1)),
        ]),
      ],
      fixes: [
        SourceFix('Use Sizes.large', [
          SourceEdit(
            'lib/a.dart',
            _numberOffset,
            '32',
            'Sizes.large',
            importUri: 'package:demo/b.dart',
          ),
        ]),
      ],
    ),
  ],
);

/// A `FittedBox` to extract into a new widget, in `lib/a.dart`.
const RepeatedSettingsReview _extractReview = RepeatedSettingsReview(
  widgetCount: 2,
  fileCount: 2,
  takenNames: {'FittedBox'},
  findings: [
    RepeatedSettingsFinding(
      kind: RepeatedSettingsFindingKind.clone,
      widget: 'FittedBox',
      variants: [
        RepeatedSettingsVariant('fit: BoxFit.fitHeight', [
          RepeatedSettingsLocation(SourceLocation('lib/a.dart', 1)),
        ]),
      ],
      fixes: [
        SourceFix(
          'Extract widget…',
          [
            SourceEdit(
              'lib/a.dart',
              0,
              'FittedBox()',
              '${SourceFix.widgetName}()',
              importUri: 'package:demo/widgets/${SourceFix.widgetFile}.dart',
            ),
          ],
          created: {
            'lib/widgets/${SourceFix.widgetFile}.dart':
                'class ${SourceFix.widgetName} {}',
          },
          nameHint: 'HighFittedBox',
        ),
      ],
    ),
  ],
);

/// Offset of the number in [_numberReview]'s file, `Icon(size: 32)`.
const int _numberOffset = 11;

/// A pure widget kept with the screens, and a model kept with the
/// services whose place is taken.
const FileLayoutReview _layoutReview = FileLayoutReview(
  fileCount: 10,
  packageName: 'demo',
  moves: [
    FileMove(
      category: CodeCategory.widgets,
      location: SourceLocation('lib/screens/score_card.dart', 3),
      target: 'lib/widgets/score_card.dart',
      name: 'ScoreCard',
    ),
    FileMove(
      category: CodeCategory.models,
      location: SourceLocation('lib/services/score.dart', 1),
      target: 'lib/models/score.dart',
      name: 'Score',
      blocker: 'lib/models/score.dart already exists',
    ),
  ],
);

void main() {
  /// Shows the Analyzer tab with [shown] picked, its Repeated Widget
  /// Settings reviewing [review] and its File Layout [layout], each still
  /// reviewing when null, reading, writing and listing the files of
  /// [reader] when given; returns its provider scope.
  Future<ProviderContainer> pumpPanel(
    WidgetTester tester,
    RepeatedSettingsReview? review, {
    FileLayoutReview? layout,
    AnalyzerReview shown = AnalyzerReview.repeated,
    FakeFileContentReader? reader,
  }) async {
    SharedPreferences.setMockInitialValues({
      PrefKeys.analyzerReview: shown.name,
    });
    final container = ProviderContainer(
      overrides: [
        repeatedSettingsReviewProvider.overrideWith(
          (_) => review ?? Completer<RepeatedSettingsReview?>().future,
        ),
        fileLayoutReviewProvider.overrideWith(
          (_) => layout ?? Completer<FileLayoutReview?>().future,
        ),
        if (reader != null) ...[
          fileContentReaderProvider.overrideWithValue(reader),
          fileMoverProvider.overrideWithValue(
            FileMover(
              reader: reader,
              listDartFiles: (_) async => reader.files.keys.toList(),
            ),
          ),
        ],
        codeFormatterProvider.overrideWithValue(const FakeCodeFormatter()),
        // No analysis worker: the fixes' files are fakes
        referenceFinderProvider.overrideWithValue(null),
        viewDialogReviewProvider.overrideWith(
          (_) => Completer<ViewDialogReview?>().future,
        ),
      ],
    );
    addTearDown(container.dispose);
    openProjectAt(container, '/p');
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(body: AnalyzerPanel(projectPath: '/p')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets('shows each finding with its variants and places', (
    tester,
  ) async {
    await pumpPanel(tester, _review);

    expect(find.text(AnalyzerReview.repeated.label), findsOneWidget);
    // The review's tab counts its findings, as the section does
    expect(find.text('1'), findsNWidgets(2));
    expect(_sectionTitled('Drifted copies', count: 1), findsOneWidget);
    expect(find.text('Icon · color'), findsOneWidget);
    expect(find.text('color ?? colorScheme.primary'), findsOneWidget);
    expect(find.text('MenuRow'), findsOneWidget);
  });

  testWidgets('each place shows whether it is in a view or a widget, with '
      "File Layout's glyphs", (tester) async {
    await pumpPanel(tester, _review);

    Finder glyphOf(String name) => find.descendant(
      of: find.ancestor(of: find.text(name), matching: find.byType(TreeRow)),
      matching: find.byType(Icon),
    );
    expect(
      tester.widget<Icon>(glyphOf('StatusScreen')).icon,
      CodeCategory.views.icon,
    );
    expect(
      tester.widget<Icon>(glyphOf('MenuRow')).icon,
      CodeCategory.widgets.icon,
    );
    expect(
      find.byTooltip('lib/ui/status_screen.dart\n\nIn a view'),
      findsOneWidget,
    );
    expect(
      find.byTooltip('lib/widgets/menu_row.dart\n\nIn a widget'),
      findsOneWidget,
    );
  });

  testWidgets('a place opens its file, the review staying in view', (
    tester,
  ) async {
    final container = await pumpPanel(tester, _review);

    await tester.tap(find.text('MenuRow'));
    await tester.pumpAndSettle();

    expect(
      container.read(selectedFileProvider)?.path,
      '/p/lib/widgets/menu_row.dart',
    );
    expect(find.text('Icon · color'), findsOneWidget);
  });

  testWidgets('Fix rewrites the places of a finding', (tester) async {
    final reader = FakeFileContentReader()
      ..files['/p/lib/a.dart'] = 'Icon(size: 32)';
    await pumpPanel(tester, _numberReview, reader: reader);

    await tester.tap(find.text('Use AppIconSize.large'));
    await tester.pumpAndSettle();

    expect(reader.files['/p/lib/a.dart'], 'Icon(size: AppIconSize.large)');
    expect(find.text('Fixed 1 place'), findsOneWidget);
  });

  testWidgets('a fix adding a Layers issue is refused, writing nothing', (
    tester,
  ) async {
    final reader = FakeFileContentReader()
      ..files['/p/lib/a.dart'] = 'Icon(size: 32)';
    await pumpPanel(tester, _cycleReview, reader: reader);

    await tester.tap(find.text('Use Sizes.large'));
    // The Layers check runs in a background isolate
    final refused = find.textContaining(
      'Not fixed: it would add a Layers issue',
    );
    await settle(tester, until: () => refused.evaluate().isNotEmpty);
    await tester.pumpAndSettle();

    expect(reader.files['/p/lib/a.dart'], 'Icon(size: 32)');
    expect(refused, findsOneWidget);
  });

  testWidgets('a finding code cannot fix says why and offers the AI', (
    tester,
  ) async {
    await pumpPanel(tester, _review);

    expect(find.text(RepeatedSettingsFindingKind.drift.noFix), findsOneWidget);
    expect(find.text('Fix with AI'), findsOneWidget);
  });

  testWidgets('extracting a widget asks its name, then writes it', (
    tester,
  ) async {
    final reader = FakeFileContentReader()
      ..files['/p/lib/a.dart'] = 'FittedBox()';
    await pumpPanel(tester, _extractReview, reader: reader);

    await tester.tap(find.text('Extract widget…'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'RightFittedBox');
    await tester.tap(find.text('Extract'));
    await tester.pumpAndSettle();

    expect(
      reader.files['/p/lib/widgets/right_fitted_box.dart'],
      'class RightFittedBox {}\n',
    );
    expect(
      reader.files['/p/lib/a.dart'],
      "import 'package:demo/widgets/right_fitted_box.dart';\n\n"
      'RightFittedBox()',
    );
  });

  testWidgets('a name the project sees already is refused', (tester) async {
    final reader = FakeFileContentReader()
      ..files['/p/lib/a.dart'] = 'FittedBox()';
    await pumpPanel(tester, _extractReview, reader: reader);

    await tester.tap(find.text('Extract widget…'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'FittedBox');
    await tester.tap(find.text('Extract'));
    await tester.pumpAndSettle();

    expect(find.text('FittedBox is taken: pick another name'), findsOneWidget);
    expect(reader.files.keys, ['/p/lib/a.dart']);
  });

  testWidgets('while it reviews, only the tab rings: the message shows '
      'without a bar and Refresh is just disabled', (tester) async {
    // Settling proves nothing spins in the panel
    await pumpPanel(tester, null);

    expect(find.text('Comparing the widgets of lib…'), findsOneWidget);
    expect(find.byType(BusyBar), findsNothing);
    expect(tester.widget<TaskRing>(find.byType(TaskRing)).spinning, isFalse);
    expect(tester.widget<TaskButton>(find.byType(TaskButton)).onRun, isNull);
  });

  testWidgets('a project without repetition says so', (tester) async {
    await pumpPanel(
      tester,
      const RepeatedSettingsReview(findings: [], widgetCount: 4, fileCount: 2),
    );

    expect(find.text('No repeated widget settings found'), findsOneWidget);
  });

  testWidgets('opens on the File Layout: each kind, where it belongs and '
      'its files outside it', (tester) async {
    await pumpPanel(
      tester,
      null,
      layout: _layoutReview,
      shown: AnalyzerReview.layout,
    );

    expect(find.text(AnalyzerReview.layout.label), findsOneWidget);
    // The review's tab counts the files FIDE can move, as the Widgets
    // section does; the model that can't move is neither counted nor
    // shown until its fold opens
    expect(find.text('1'), findsNWidgets(2));
    expect(_sectionTitled('Widgets', count: 1), findsOneWidget);
    expect(find.text("1 file FIDE can't move"), findsOneWidget);
    expect(find.text('score.dart'), findsNothing);
    expect(
      find.text(FileLayoutReview.describe(CodeCategory.widgets)),
      findsOneWidget,
    );
    expect(find.text('score_card.dart'), findsOneWidget);
    expect(find.text('From lib/screens to lib/widgets'), findsOneWidget);
    expect(find.text('ScoreCard'), findsOneWidget);
  });

  testWidgets('a file asked for has its card scrolled into view', (
    tester,
  ) async {
    const count = 60;
    const asked = count - 2;
    final container = await pumpPanel(
      tester,
      null,
      layout: FileLayoutReview(
        fileCount: count,
        packageName: 'demo',
        moves: [
          for (var i = 0; i < count; i++)
            FileMove(
              category: CodeCategory.widgets,
              location: SourceLocation('lib/screens/w$i.dart', 1),
              target: 'lib/widgets/w$i.dart',
              name: 'W$i',
            ),
        ],
      ),
      shown: AnalyzerReview.layout,
    );
    // Built as they scroll into view: the card asked for is not yet
    expect(find.text('w$asked.dart', skipOffstage: false), findsNothing);

    container
        .read(analyzerRevealPathProvider.notifier)
        .set('/p/lib/screens/w$asked.dart');
    await tester.pumpAndSettle();

    expect(find.text('w$asked.dart').hitTestable(), findsOneWidget);
    expect(container.read(analyzerRevealPathProvider), isNull);
  });

  testWidgets('a file that cannot move says why, without Move, once its '
      'fold opens', (tester) async {
    await pumpPanel(
      tester,
      null,
      layout: _layoutReview,
      shown: AnalyzerReview.layout,
    );

    await tester.tap(find.text("1 file FIDE can't move"));
    await tester.pumpAndSettle();

    expect(find.text('lib/models/score.dart already exists'), findsOneWidget);
    // Only the widget can move
    expect(find.text('Move'), findsOneWidget);
    expect(find.text('Move All'), findsNothing);
  });

  testWidgets('Move moves the file, its importers pointed at its new place', (
    tester,
  ) async {
    final reader = FakeFileContentReader()
      ..files['/p/lib/screens/score_card.dart'] = 'class ScoreCard {}\n'
      ..files['/p/lib/main.dart'] =
          "import 'package:demo/screens/score_card.dart';\n\n"
          'void main() {}\n';
    await pumpPanel(
      tester,
      null,
      layout: _layoutReview,
      shown: AnalyzerReview.layout,
      reader: reader,
    );

    await tester.tap(find.text('Move'));
    await tester.pumpAndSettle();

    expect(
      reader.files['/p/lib/widgets/score_card.dart'],
      'class ScoreCard {}\n',
    );
    expect(reader.files.containsKey('/p/lib/screens/score_card.dart'), isFalse);
    expect(
      reader.files['/p/lib/main.dart'],
      "import 'package:demo/widgets/score_card.dart';\n\n"
      'void main() {}\n',
    );
    expect(find.text('Moved 1 file'), findsOneWidget);
  });

  testWidgets('picking the other review shows it, and is kept', (tester) async {
    final container = await pumpPanel(
      tester,
      _review,
      layout: _layoutReview,
      shown: AnalyzerReview.layout,
    );

    await tester.tap(find.text(AnalyzerReview.repeated.label));
    await tester.pumpAndSettle();

    expect(find.text('Icon · color'), findsOneWidget);
    expect(find.text('score_card.dart'), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(
      prefs.getString(PrefKeys.analyzerReview),
      AnalyzerReview.repeated.name,
    );
    expect(container.read(fileLayoutReviewProvider).value, _layoutReview);
  });

  testWidgets('a project with every file in its folder says so', (
    tester,
  ) async {
    await pumpPanel(
      tester,
      null,
      layout: const FileLayoutReview(moves: [], fileCount: 4),
      shown: AnalyzerReview.layout,
    );

    expect(find.text('Every file is in its folder'), findsOneWidget);
  });
}

/// The section heading [text], its [count] beside it, never in the title.
Finder _sectionTitled(String text, {required int count}) =>
    find.byWidgetPredicate(
      (widget) =>
          widget is SectionTitle &&
          widget.text == text &&
          widget.count == count,
    );
