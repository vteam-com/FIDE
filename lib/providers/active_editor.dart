import 'package:fide/services/editor_commands.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Routes [EditorCommands] to the editor that is currently mounted.
///
/// The editor attaches itself on mount and detaches on dispose; while no
/// editor is attached every command is a no-op.
class ActiveEditor implements EditorCommands {
  /// The file whose diff view shows once the editor loads it; null when
  /// none is asked for.
  String? _diffRequest;

  EditorCommands? _editor;

  /// Makes [editor] the target of subsequent commands.
  void attach(EditorCommands editor) => _editor = editor;

  /// Stops routing to [editor], unless another editor has attached since.
  void detach(EditorCommands editor) {
    if (identical(_editor, editor)) {
      _editor = null;
    }
  }

  @override
  void close() => _editor?.close();

  @override
  void findNext() => _editor?.findNext();

  @override
  Future<void> formatFile() async => _editor?.formatFile();

  @override
  void findPrevious() => _editor?.findPrevious();

  @override
  Future<void> goToDefinition() async => _editor?.goToDefinition();

  @override
  void showActions() => _editor?.showActions();

  @override
  void openSearch() => _editor?.openSearch();

  @override
  void navigateToLine(int lineNumber, {int column = 1}) =>
      _editor?.navigateToLine(lineNumber, column: column);

  @override
  Future<void> save() async => _editor?.save();

  /// Shows [filePath]'s diff view: right away when the editor shows it,
  /// else once the editor loads it, as [takeDiffRequest] tells it.
  void requestDiff(String filePath) =>
      _diffRequest = showDiffOf(filePath) ? null : filePath;

  @override
  bool showDiffOf(String filePath) => _editor?.showDiffOf(filePath) ?? false;

  /// Whether [requestDiff] asked for [filePath]'s diff view, just loaded by
  /// the editor; the request is spent either way, as it was for the file
  /// opened next.
  bool takeDiffRequest(String filePath) {
    final requested = _diffRequest == filePath;
    _diffRequest = null;
    return requested;
  }

  @override
  String get searchSeed => _editor?.searchSeed ?? '';
}

/// Provides the [ActiveEditor] that menus, shortcuts and panels send
/// editor commands through.
final activeEditorProvider = Provider<ActiveEditor>((_) => ActiveEditor());
