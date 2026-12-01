import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:fide/widgets/empty_state.dart';
import 'package:fide/widgets/loading_indicator.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Centered "No project loaded" message for panels that need an open
/// project, a [LoadingIndicator] while one is loading or the panel's own
/// data for it is still on its way.
class NoProjectPlaceholder extends ConsumerWidget {
  /// Creates the placeholder.
  const NoProjectPlaceholder({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // A panel catching up with a project just loaded (the overview's first
    // analysis follows the load) still shows it loading
    if (ref.watch(projectLoadingProvider) || ref.watch(projectLoadedProvider)) {
      return const LoadingIndicator();
    }
    return const EmptyState(
      message: 'No project loaded',
      icon: Icons.folder_open,
    );
  }
}
