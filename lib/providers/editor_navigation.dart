import 'package:fide/constants/constants.dart';
import 'package:fide/models/file_system_item.dart';
import 'package:fide/models/search_result.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/providers/active_editor.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/center_view.dart';
import 'package:fide/providers/provider_read.dart';
import 'package:fide/services/file_type_utils.dart';

/// Opens [filePath] in the editor: see [openItem].
void openFile(ProviderRead read, String filePath) =>
    openItem(read, FileSystemItem.fromPath(filePath));

/// Opens [item] in the editor, the one way to open a file, from any panel:
/// closes the center view showing, which closing the file returns to,
/// even when the file was already the active one.
void openItem(ProviderRead read, FileSystemItem item) {
  if (read(centerViewProvider) case final view?) {
    read(centerViewOpenedFileProvider.notifier)
        .set((view: view, path: item.path));
  }
  read(centerViewProvider.notifier).set(null);
  read(selectedFileProvider.notifier).set(item);
}

/// Opens every file of [filePaths], listed the most recent first, each in
/// its tab, then shows the first, as Reopen All does.
Future<void> reopenFiles(ProviderRead read, List<String> filePaths) async {
  final documents = read(openDocumentsProvider.notifier);
  // The oldest first, so the tabs read in the order the files showed
  for (final path in filePaths.skip(1).toList().reversed) {
    await documents.open(path);
  }
  if (filePaths.firstOrNull case final first?) openFile(read, first);
}

/// Opens [filePath] in the editor and moves the caret to 1-based [line]
/// and [column].
Future<void> openFileAtLine(
  ProviderRead read,
  String filePath,
  int line, {
  int column = 1,
}) async {
  // Read before the pause: the calling widget may be gone after it
  final editor = read(activeEditorProvider);
  openFile(read, filePath);
  await Future.delayed(AppDuration.editorScroll);
  editor.navigateToLine(line, column: column);
}

/// Opens the file of [location] with the caret at its line and column.
Future<void> openLocation(ProviderRead read, SourceLocation location) =>
    openFileAtLine(read, location.path, location.line, column: location.column);

/// Opens the file of [place] (a search match, a caller, a callee, a
/// definition) with the caret on the name it marks.
Future<void> openPlace(ProviderRead read, SearchResult place) => openFileAtLine(
  read,
  place.location.path,
  place.location.line,
  column: place.matchStart + 1,
);

/// Opens [item] in the editor showing its changes since the last commit,
/// the one diff view, wherever it is asked for; as [openItem] does when it
/// has none to show: a folder, a deleted file, or one only shown whole,
/// such as a sound.
void openFileDiff(ProviderRead read, FileSystemItem item) {
  final hasDiff =
      !item.isDirectory &&
      item.gitStatus != GitFileStatus.deleted &&
      FileTypeUtils.viewKindOf(item.path).hasDiffView;
  if (hasDiff) read(activeEditorProvider).requestDiff(item.path);
  openItem(read, item);
}
