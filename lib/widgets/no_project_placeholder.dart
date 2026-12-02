import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:fide/widgets/empty_state.dart';
import 'package:fide/widgets/inline_spinner.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

/// Centered "No project loaded" message for panels that need an open
/// project; while one loads, its folder's name over a spinner.
class NoProjectPlaceholder extends ConsumerWidget {
  /// Creates the placeholder.
  const NoProjectPlaceholder({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loadingPath = ref.watch(loadingProjectPathProvider);
    if (loadingPath != null) {
      return EmptyState(
        message: 'Loading ${p.basename(loadingPath)}…',
        child: const InlineSpinner(),
      );
    }
    return const EmptyState(
      message: 'No project loaded',
      icon: Icons.folder_open,
    );
  }
}
