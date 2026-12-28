import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/file_extension.dart';
import 'package:fide/widgets/clickable.dart';
import 'package:fide/widgets/empty_state.dart';
import 'package:fide/widgets/open_url.dart';
import 'package:fide/widgets/primary_button.dart';
import 'package:material_ui/material_ui.dart';

/// Renders the placeholder shown for unsupported file types.
class EditorScreenUnsupportedFileView extends StatelessWidget {
  /// Creates the unsupported-file placeholder.
  const EditorScreenUnsupportedFileView({
    super.key,
    required this.filePath,
    required this.onOpenAsPlainText,
  });

  /// Where users ask for support of new file types.
  static const String _issuesUrl =
      'https://github.com/${AppName.repository}/issues';

  /// The file that can't be shown.
  final String filePath;

  /// Opens [filePath] in the code editor as plain text instead.
  final VoidCallback onOpenAsPlainText;

  @override
  Widget build(BuildContext context) {
    final extension = fileExtensionOf(filePath).toUpperCase();
    return EmptyState(
      icon: Icons.insert_drive_file_outlined,
      title: extension.isEmpty
          ? EditorStrings.filesWithoutAnExtensionAre
          : EditorStrings.theFileTypeExtensionIsNot(extension),
      message: EditorStrings.openItAsPlainText,
      child: Column(
        spacing: AppSpacing.xLarge,
        children: [
          PrimaryButton(
            label: EditorStrings.openAsPlainText,
            icon: Icons.description_outlined,
            onPressed: onOpenAsPlainText,
          ),
          Clickable(
            onTap: () => openUrl(context, _issuesUrl),
            child: Text(
              EditorStrings.requestSupportForThisTypeAt(_issuesUrl),
              textAlign: TextAlign.center,
              style: AppTextStyle.link(context),
            ),
          ),
        ],
      ),
    );
  }
}
