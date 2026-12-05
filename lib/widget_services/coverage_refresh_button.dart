import 'package:fide/providers/app_providers.dart';
import 'package:fide/widget_services/test_runs.dart';
import 'package:fide/widgets/refresh_button.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The Refresh of the Test tab's Coverage view: Run All Tests, the one run
/// measuring coverage. The tab rings while it runs, so the button is only
/// disabled meanwhile.
class CoverageRefreshButton extends ConsumerWidget {
  /// Creates the button.
  const CoverageRefreshButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final projectPath = ref.watch(currentProjectPathProvider);
    final busy = ref.watch(TestRuns.coverageBusyProvider);
    return RefreshButton(
      onPressed: busy || projectPath == null
          ? null
          : () => TestRuns.runAll(context, ref, projectPath),
    );
  }
}
