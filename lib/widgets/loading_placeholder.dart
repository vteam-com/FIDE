import 'package:fide/constants/constants.dart';
import 'package:fide/widgets/empty_state.dart';
import 'package:material_ui/material_ui.dart';

/// The space of content that is still loading: Material 3 Expressive's
/// loading indicator centered in it, under [message] when given; one look
/// for every page and panel loading, the open project's included.
class LoadingPlaceholder extends StatelessWidget {
  /// Creates the placeholder of loading content.
  const LoadingPlaceholder({super.key, this.message});

  /// The indicator, morphing on its own layer, so each frame repaints it
  /// alone, not the panel around it.
  static const Widget _indicator = RepaintBoundary(child: LoadingIndicator());

  /// What is loading; the indicator alone when null.
  final String? message;

  @override
  Widget build(BuildContext context) {
    final message = this.message;
    if (message == null) {
      // Centered in a bounded space, as tall as itself in a scrolling one
      return const Center(
        child: Padding(padding: AppPadding.panelContent, child: _indicator),
      );
    }
    return EmptyState(message: message, child: _indicator);
  }
}
