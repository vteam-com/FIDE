part 'editor_commands.editor_document.dart';
part 'editor_commands.editor_find.dart';
part 'editor_commands.editor_navigation.dart';

/// Commands the app shell (menus, shortcuts, panels) sends to the editor:
/// every [EditorNavigation], [EditorFind] and [EditorDocument] command,
/// plus the light bulb's menu. Clients needing only some of them depend
/// on the narrow interface instead.
///
/// Implemented by the mounted editor and by `ActiveEditor`, which routes
/// each call to whichever editor is currently attached.
abstract interface class EditorCommands
    implements EditorNavigation, EditorFind, EditorDocument {
  /// Opens the light bulb's menu at the caret: what to do with the name
  /// there and its file.
  void showActions();
}
