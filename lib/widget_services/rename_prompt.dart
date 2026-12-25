import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/readable_error.dart';
import 'package:fide/widgets/message_box.dart';
import 'package:material_ui/material_ui.dart';

/// Renaming across the project, wherever it starts (a declaration from
/// the outline or the caret, a file or folder from the project tree, a
/// word from the Spelling card): one prompt, one report.
class RenamePrompt {
  const RenamePrompt._();

  /// The icon of the Rename actions.
  static const IconData icon = Icons.drive_file_rename_outline;

  /// Asks for the new name of [name], in a prompt titled `Rename <name>`
  /// and filled with [name] itself, proposing none; null when the user
  /// cancels, leaves it empty or as it is, or [context] is gone.
  static Future<String?> ask(
    BuildContext context, {
    required String name,
  }) async {
    final newName = await MessageBox.promptForText(
      context,
      title: EditorStrings.renameName(name),
      labelText: EditorStrings.newName,
      hintText: EditorStrings.enterTheNewName,
      confirmLabel: EditorStrings.renameAction,
      initialText: name,
    );
    return !context.mounted ||
            newName == null ||
            newName.isEmpty ||
            newName == name
        ? null
        : newName;
  }

  /// Asks for the new name of [name] ([ask]) and gives it to [rename],
  /// which renames it and returns the files rewritten, reporting how
  /// many, or why it failed; nothing happens when the name is left as it
  /// is.
  static Future<void> show(
    BuildContext context, {
    required String name,
    required Future<Map<String, String>> Function(String newName) rename,
  }) async {
    final newName = await ask(context, name: name);
    if (newName == null || !context.mounted) return;

    try {
      final files = await rename(newName);
      if (!context.mounted) return;
      MessageBox.showSuccess(
        context,
        files.length <= 1
            ? EditorStrings.renamedNameToNewName(name, newName)
            : EditorStrings.renamedNameToNewNameInFiles(
                name,
                newName,
                files.length.count(AppStrings.fileNoun),
              ),
      );
    } catch (e) {
      if (context.mounted) {
        MessageBox.showError(
          context,
          ReadableError.failed(EditorStrings.renameVerb, e),
        );
      }
    }
  }
}
