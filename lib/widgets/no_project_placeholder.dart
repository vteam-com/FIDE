import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:fide/widgets/empty_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Centered "No project loaded" message for panels that need an open
/// project, saying the project is loading while one is: a message alone,
/// as a panel's tab ring may already show the work.
class NoProjectPlaceholder extends ConsumerWidget {
  /// Creates the placeholder.
  const NoProjectPlaceholder({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return EmptyState(
      message: ref.watch(projectLoadingProvider)
          ? 'Loading project…'
          : 'No project loaded',
      icon: Icons.folder_open,
    );
  }
}
