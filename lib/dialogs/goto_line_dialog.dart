import 'package:fide/constants/app_strings.dart';
import 'package:fide/services/editor_commands.dart';
import 'package:fide/widgets/message_box.dart';
import 'package:material_ui/material_ui.dart';

/// "Go to Line" dialog for the active editor.
class GotoLineDialog {
  /// Shows the dialog; a valid entry moves [editor]'s caret to that line.
  static Future<void> show(
    BuildContext context,
    EditorNavigation editor,
  ) async {
    final value = await MessageBox.promptForText(
      context,
      title: AppStrings.goToLine,
      labelText: EditorStrings.lineNumber,
      hintText: EditorStrings.enterLineNumber,
      confirmLabel: EditorStrings.go,
      keyboardType: TextInputType.number,
    );
    if (value == null || value.isEmpty) return;

    final lineNumber = int.tryParse(value);
    if (lineNumber != null && lineNumber > 0) {
      editor.navigateToLine(lineNumber);
    } else if (context.mounted) {
      MessageBox.showError(context, EditorStrings.pleaseEnterAValidLine);
    }
  }
}
