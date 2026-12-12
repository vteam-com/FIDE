import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/providers/editor_navigation.dart';
import 'package:fide/widgets/compact_icon_button.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

/// Open in FIDE as a row's or a header's button, the file menus' Open in
/// FIDE (`FileAction.open`): opens the file at [path] in the editor, at
/// [line] when given; pressed in a dialog, it closes the dialog first, so
/// the editor shows.
class OpenInFideButton extends ConsumerWidget {
  /// Creates the button opening [path], disabled when it is null.
  const OpenInFideButton({
    super.key,
    required this.path,
    this.line,
    this.tooltip,
  });

  /// The file to open; null disables the button.
  final String? path;

  /// The 1-based line to put the caret on; null leaves it where the
  /// editor had it.
  final int? line;

  /// Overrides the tooltip, `Open in FIDE: <file name>`, such as to tell
  /// why the button is disabled.
  final String? tooltip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final path = this.path;
    return CompactIconButton(
      icon: AppIcon.openInFide,
      tooltip:
          tooltip ??
          (path == null
              ? AppStrings.openInFide
              : '${AppStrings.openInFide}: ${p.basename(path)}'),
      onPressed: path == null ? null : () => _open(context, ref, path),
    );
  }

  /// Closes the dialog the button is in, if any, then opens [path].
  void _open(BuildContext context, WidgetRef ref, String path) {
    final read = ref.read;
    if (ModalRoute.of(context) is PopupRoute) Navigator.of(context).pop();
    switch (line) {
      case final line?:
        openFileAtLine(read, path, line);
      case null:
        openFile(read, path);
    }
  }
}
