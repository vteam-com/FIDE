import 'package:fide/constants/constants.dart';
import 'package:fide/models/folder_view.dart';
import 'package:fide/providers/left_panel_tab.dart';
import 'package:fide/providers/right_panel_tab.dart';
import 'package:fide/widget_services/file_action.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every copy shows the one copy glyph', () {
    for (final action in FileAction.values.where((a) => a.isCopy)) {
      expect(action.icon, AppIcon.copy, reason: action.name);
    }
  });

  test('a reveal in FIDE shows its tab glyph; the file manager its own', () {
    expect(FileAction.revealInExplorer.icon, LeftPanelTab.folder.icon);
    expect(FileAction.revealInOrganized.icon, FolderView.organized.icon);
    expect(FileAction.revealInAnalyzer.icon, RightPanelTab.analyzer.icon);
    final others = FileAction.values
        .where((a) => a != FileAction.revealInFileManager)
        .map((a) => a.icon);
    expect(others, isNot(contains(FileAction.revealInFileManager.icon)));
    expect(
      FileAction.revealInFileManager.icon,
      isNot(LeftPanelTab.folder.icon),
    );
  });
}
