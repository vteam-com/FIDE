import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/sub_tab_view.dart';
import 'package:material_ui/material_ui.dart';

/// The reviews the Analyzer tab shows, one at a time; each value's `name`
/// is how the choice is saved.
enum AnalyzerReview implements SubTabView {
  /// The files outside the folder their kind belongs in.
  layout(AnalyzerStrings.fileLayout, Icons.drive_file_move_outline),

  /// The widget settings the project writes more than once.
  repeated(AnalyzerStrings.repeatedWidgetSettings, AppIcon.repeated),

  /// The dialogs the views build themselves.
  dialogs(AnalyzerStrings.dialogsInViews, Icons.chat_bubble_outline);

  const AnalyzerReview(this.label, this.icon);

  @override
  final String label;

  @override
  final IconData icon;
}
