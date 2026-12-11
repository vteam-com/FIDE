import 'package:fide/widgets/refresh_button.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The Refresh of a view showing one analysis of the open project, such
/// as the spelling, the color contrast or the app icons: reads
/// [provider] again, disabled while it runs, its ring showing the run
/// unless the tab of the panel showing it rings for it ([isRinged]),
/// whose ring wins meanwhile.
class AnalysisRefreshButton extends ConsumerWidget {
  /// Creates the button reading [provider] again.
  const AnalysisRefreshButton(
    this.provider, {
    super.key,
    this.isRinged = false,
  });

  /// Whether the tab of the panel showing the button rings while
  /// [provider] runs, as the Analyzer tab does: the button is then only
  /// disabled meanwhile, without its ring.
  final bool isRinged;

  /// The analysis the button reads again.
  final FutureProvider<Object?> provider;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isLoading = ref.watch(provider.select((value) => value.isLoading));
    return RefreshButton(
      busy: isLoading && !isRinged,
      onPressed: isLoading ? null : () => ref.invalidate(provider),
    );
  }
}
