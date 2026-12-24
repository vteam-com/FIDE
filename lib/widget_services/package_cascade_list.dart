import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/package_cascade.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/widgets/badge_status.dart';
import 'package:fide/widgets/status_indicator.dart';
import 'package:material_ui/material_ui.dart';

/// The packages moving with one when the user upgrades or overrides it
/// ([PackageCascade]), under the heading [heading] words for their count,
/// each with the versions it moves between, a breaking move tagged; then
/// a note when pub may name more.
class PackageCascadeList extends StatelessWidget {
  /// Creates the list of [cascade]'s moves, headed by [heading].
  const PackageCascadeList(this.cascade, {super.key, required this.heading});

  /// The packages moving.
  final PackageCascade cascade;

  /// The heading of the list, given how many move (`7 packages`).
  final String Function(String count) heading;

  @override
  Widget build(BuildContext context) {
    final moves = cascade.moves;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.tiny,
      children: [
        if (moves.isNotEmpty)
          StatusIndicator.tone(
            StatusTone.info,
            label: heading(moves.length.count(AppStrings.packageNoun)),
          ),
        for (final move in moves)
          Wrap(
            spacing: AppSpacing.medium,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(move.text, style: AppTextStyle.secondary(context)),
              if (move.isBreaking)
                BadgeStatus.tone(
                  StatusTone.warning,
                  text: PackageStrings.breaking,
                ),
            ],
          ),
        if (!cascade.isComplete)
          StatusIndicator.tone(
            StatusTone.info,
            label: PackageStrings.cascadeMayNeedMore,
          ),
      ],
    );
  }
}
