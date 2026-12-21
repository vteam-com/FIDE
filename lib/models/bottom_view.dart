import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/sub_tab_view.dart';
import 'package:material_ui/material_ui.dart';

/// The views the bottom panel shows, one at a time; each value's `name`
/// is how the choice is saved.
enum BottomView implements SubTabView {
  /// The shell in the project folder.
  terminal(AppStrings.terminal, Icons.terminal),

  /// The output of the Run & Debug tab's builds and runs.
  output(RunStrings.output, Icons.notes);

  const BottomView(this.label, this.icon);

  @override
  final String label;

  @override
  final IconData icon;
}
