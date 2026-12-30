import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:fide/widgets/empty_state.dart';
import 'package:fide/widgets/loading_placeholder.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

/// Centered "No project loaded" message for panels that need an open
/// project; while one loads, its folder's name over a loading indicator.
class NoProjectPlaceholder extends ConsumerWidget {
  /// Creates the placeholder.
  const NoProjectPlaceholder({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loadingPath = ref.watch(loadingProjectPathProvider);
    if (loadingPath != null) {
      return LoadingPlaceholder(
        message: AppStrings.loadingLoadingPath(p.basename(loadingPath)),
      );
    }
    return const EmptyState(
      message: AppStrings.noProjectIsOpen,
      icon: AppIcon.openProject,
    );
  }
}
