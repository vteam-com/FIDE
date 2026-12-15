import 'package:fide/models/bottom_view.dart';
import 'package:fide/panels/center/run_output_view.dart';
import 'package:fide/panels/center/terminal_panel.dart';
import 'package:fide/providers/bottom_view_notifier.dart';
import 'package:fide/widgets/sub_tab_bar.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The bottom panel: the terminal or the output of the app's builds and
/// runs, picked from its sub tabs. The terminal stays built while the
/// output shows, so its shell keeps running.
class BottomPanel extends ConsumerStatefulWidget {
  /// Creates the panel.
  const BottomPanel({super.key});

  @override
  ConsumerState<BottomPanel> createState() => _BottomPanelState();
}

class _BottomPanelState extends ConsumerState<BottomPanel> {
  @override
  void initState() {
    super.initState();
    ref.read(bottomViewProvider.notifier).load();
  }

  @override
  Widget build(BuildContext context) {
    final view = ref.watch(bottomViewProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SubTabBar<BottomView>(
          values: BottomView.values,
          selected: view,
          onSelected: ref.read(bottomViewProvider.notifier).select,
        ),
        Expanded(
          child: IndexedStack(
            index: view.index,
            sizing: StackFit.expand,
            children: const [TerminalPanel(), RunOutputView()],
          ),
        ),
      ],
    );
  }
}
