import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/widgets/badge_status.dart';
import 'package:material_ui/material_ui.dart';

/// A package's versions dimmed, as its row and the packages moving with
/// another tell them (`4.7.1 → 4.8.0`), a move crossing a breaking version
/// tagged.
class PackageVersionsLabel extends StatelessWidget {
  /// Creates the label of [versions], tagged when [isBreaking].
  const PackageVersionsLabel(
    this.versions, {
    super.key,
    this.isBreaking = false,
  });

  /// Whether the move crosses a breaking version.
  final bool isBreaking;

  /// The versions, such as `4.7.1 → 4.8.0`.
  final String versions;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: AppSpacing.medium,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Text(versions, style: AppTextStyle.secondary(context)),
      if (isBreaking)
        BadgeStatus.tone(StatusTone.warning, text: PackageStrings.breaking),
    ],
  );
}
