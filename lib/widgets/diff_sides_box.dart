import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/widgets/outlined_surface.dart';
import 'package:fide/widgets/pane_divider.dart';
import 'package:fide/widgets/surface_header_band.dart';
import 'package:fide/widgets/surface_padding.dart';
import 'package:material_ui/material_ui.dart';

/// The box of every diff, of a text or an image: a header band naming
/// its Original and Modified sides, each with its facts, the [actions] at
/// its end, over the diff itself, [child].
class DiffSidesBox extends StatelessWidget {
  /// Creates the box of the diff [child].
  const DiffSidesBox({
    super.key,
    required this.child,
    this.originalFacts = const [],
    this.modifiedFacts = const [],
    this.actions = const [],
  });

  /// Buttons at the header's end, such as moving between changes.
  final List<Widget> actions;

  /// The diff, under the header.
  final Widget child;

  /// What is known of the modified side, such as its size; none when
  /// empty.
  final List<String> modifiedFacts;

  /// What is known of the original side; none when empty.
  final List<String> originalFacts;

  @override
  Widget build(BuildContext context) {
    return OutlinedSurface(
      padding: SurfacePadding.none,
      child: Column(
        children: [
          SurfaceHeaderBand(
            child: Row(
              children: [
                _side(context, AppStrings.original, originalFacts),
                const SizedBox(
                  height: AppSize.diffHeaderDividerHeight,
                  child: PaneDivider(),
                ),
                _side(context, AppStrings.modified, modifiedFacts),
                ...actions,
              ],
            ),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }

  /// The side named [label], then its [facts], dimmed.
  static Widget _side(BuildContext context, String label, List<String> facts) {
    return Expanded(
      child: Text.rich(
        TextSpan(
          text: label,
          style: AppTextStyle.captionStrong,
          children: [
            for (final fact in facts)
              TextSpan(
                text: '${AppStrings.factSeparator}$fact',
                style: AppTextStyle.secondary(context),
              ),
          ],
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}
