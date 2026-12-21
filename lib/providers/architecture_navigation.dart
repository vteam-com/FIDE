import 'package:fide/providers/architecture_selection_providers.dart';
import 'package:fide/providers/panel_actions.dart';
import 'package:fide/providers/provider_read.dart';
import 'package:fide/providers/right_panel_tab.dart';

/// Selects [file] in the Architecture view, showing its details in the
/// Info tab, or clears the selection with null; [reveal] also glides the
/// graph to it, as picking it from the Info tab does.
void selectInArchitecture(
  ProviderRead read,
  String? file, {
  bool reveal = false,
}) {
  read(architectureSelectionProvider.notifier).set(file);
  if (file == null) return;
  showRightPanelTab(read, RightPanelTab.info);
  if (reveal) read(architectureRevealProvider.notifier).set(file);
}
