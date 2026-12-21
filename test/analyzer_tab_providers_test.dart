import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/analyzer_review.dart';
import 'package:fide/models/code_category.dart';
import 'package:fide/models/file_layout_review.dart';
import 'package:fide/models/repeated_settings_review.dart';
import 'package:fide/models/view_dialog_review.dart';
import 'package:fide/models/source_fix.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/providers/analyzer_tab_providers.dart';
import 'package:fide/providers/file_layout_review_provider.dart';
import 'package:fide/providers/repeated_settings_review_provider.dart';
import 'package:fide/providers/view_dialog_review_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'open_project_helper.dart';

/// A File Layout review moving [count] files, then [blocked] more it
/// can't move.
FileLayoutReview _layout(int count, {int blocked = 0}) => FileLayoutReview(
  moves: [
    for (var index = 0; index < count + blocked; index++)
      FileMove(
        category: CodeCategory.widgets,
        location: SourceLocation('lib/w$index.dart', 1),
        target: 'lib/widgets/w$index.dart',
        name: 'W$index',
        addedIssue: index < count ? null : 'Cyclic folder dependency',
      ),
  ],
  fileCount: count + blocked,
);

/// A Repeated Widget Settings review with [count] findings.
RepeatedSettingsReview _repeated(int count) => RepeatedSettingsReview(
  findings: [
    for (var index = 0; index < count; index++)
      const RepeatedSettingsFinding(
        kind: RepeatedSettingsFindingKind.clone,
        widget: 'Text',
        variants: [],
      ),
  ],
  widgetCount: count,
  fileCount: count,
);

/// A Dialogs in Views review finding a dialog in each of [paths], code
/// extracting those in [extractable].
ViewDialogReview _dialogs(
  List<String> paths, {
  Set<String> extractable = const {},
}) => ViewDialogReview(
  dialogs: [
    for (final path in paths)
      ViewDialog(
        location: SourceLocation(path, 1),
        shows: 'showDialog',
        fix: extractable.contains(path)
            ? const SourceFix(AnalyzerStrings.extractDialog, [])
            : null,
      ),
  ],
  viewCount: paths.length,
);

void main() {
  test('the badge counts nothing, starting no review, until the tab runs '
      'one', () async {
    var reviews = 0;
    final container = ProviderContainer(
      overrides: [
        fileLayoutReviewProvider.overrideWith((_) async {
          reviews++;
          return _layout(2);
        }),
        repeatedSettingsReviewProvider.overrideWith((_) async {
          reviews++;
          return _repeated(3);
        }),
      ],
    );
    addTearDown(container.dispose);
    container.listen(analyzerFindingCountProvider, (_, _) {});

    await Future<void>.delayed(Duration.zero);

    expect(container.read(analyzerFindingCountProvider), 0);
    expect(reviews, 0);
  });

  test('the badge counts the files FIDE can move and the repeated settings '
      'of the reviews the tab ran', () async {
    final container = ProviderContainer(
      overrides: [
        fileLayoutReviewProvider.overrideWith(
          (_) async => _layout(2, blocked: 4),
        ),
        repeatedSettingsReviewProvider.overrideWith((_) async => _repeated(3)),
      ],
    );
    addTearDown(container.dispose);
    container.listen(analyzerFindingCountProvider, (_, _) {});

    // The tab shows the File Layout, then the Repeated Widget Settings
    await container.read(fileLayoutReviewProvider.future);
    await Future<void>.delayed(Duration.zero);
    expect(container.read(analyzerFindingCountProvider), 2);

    await container.read(repeatedSettingsReviewProvider.future);
    await Future<void>.delayed(Duration.zero);
    expect(container.read(analyzerFindingCountProvider), 5);
  });

  test('the badge counts the dialogs code can extract, and Reveal in FIDE '
      'Analyzer finds every dialog\'s file', () async {
    final container = ProviderContainer(
      overrides: [
        viewDialogReviewProvider.overrideWith(
          (_) async => _dialogs(
            ['lib/a_view.dart', 'lib/b_view.dart'],
            extractable: {'lib/a_view.dart'},
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    openProjectAt(container, '/p');
    container
      ..listen(analyzerFindingCountProvider, (_, _) {})
      ..listen(analyzerFindingFilesProvider, (_, _) {});

    await container.read(viewDialogReviewProvider.future);
    await Future<void>.delayed(Duration.zero);

    expect(container.read(analyzerFindingCountProvider), 1);
    expect(container.read(analyzerFindingFilesProvider), {
      '/p/lib/a_view.dart': AnalyzerReview.dialogs,
      '/p/lib/b_view.dart': AnalyzerReview.dialogs,
    });
  });
}
