import 'package:fide/constants/constants.dart';
import 'package:fide/models/loading_action.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/widgets/outlined_surface.dart';
import 'package:fide/widgets/section_list.dart';
import 'package:fide/widgets/status_indicator.dart';
import 'package:fide/widgets/status_tone_style.dart';
import 'package:fide/widgets/surface_padding.dart';
import 'package:fide/widgets/tree_row.dart';
import 'package:material_ui/material_ui.dart';

/// Scrollable list of load steps in an outlined box: a step done with a
/// success or failure mark, failed steps in the error color, pending ones
/// dimmed, with no spinner of their own, the bar above being the one
/// progress indicator.
class LoadingActionsLog extends StatelessWidget {
  /// Creates a log of [actions].
  const LoadingActionsLog({super.key, required this.actions});

  /// Steps reported so far.
  final List<LoadingAction> actions;

  @override
  Widget build(BuildContext context) => OutlinedSurface(
    padding: SurfacePadding.none,
    child: SectionList.builder(
      itemCount: actions.length,
      itemBuilder: (context, index) {
        final action = actions[index];
        return Padding(
          padding: AppPadding.listItem,
          child: Row(
            spacing: AppSpacing.medium,
            children: [
              _buildStatusIcon(action.status),
              Expanded(
                child: Text(
                  action.text,
                  style: switch (action.status) {
                    LoadingStatus.pending => AppTextStyle.secondaryBody(
                      context,
                    ),
                    LoadingStatus.success => AppTextStyle.body,
                    LoadingStatus.failed => StatusTone.error.toned(
                      context,
                      AppTextStyle.body,
                    ),
                  },
                ),
              ),
            ],
          ),
        );
      },
    ),
  );

  /// A success or error mark once [status] is known; the mark's room
  /// while pending, so the steps line up.
  Widget _buildStatusIcon(LoadingStatus status) => switch (status) {
    LoadingStatus.pending => TreeRow.blankIcon,
    LoadingStatus.success => StatusIndicator.tone(StatusTone.success),
    LoadingStatus.failed => StatusIndicator.tone(StatusTone.error),
  };
}
