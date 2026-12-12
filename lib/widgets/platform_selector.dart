import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/widgets/choice_buttons.dart';
import 'package:fide/widgets/svg_icon.dart';
import 'package:material_ui/material_ui.dart';

/// Picks the platform the Execute panel builds and runs for, as every
/// one-of-N choice is picked: [ChoiceButtons], one per platform, the
/// picked one filled, the others green when the project configures them,
/// dimmed when not.
class PlatformSelector extends StatelessWidget {
  /// Creates the picker, [selectedPlatform] highlighted.
  const PlatformSelector({
    super.key,
    required this.supportedPlatforms,
    required this.selectedPlatform,
    required this.onPlatformSelected,
  });

  /// Called with the platform picked.
  final ValueChanged<FlutterPlatform> onPlatformSelected;

  /// The platform highlighted.
  final FlutterPlatform selectedPlatform;

  /// The platforms the project configures.
  final Set<FlutterPlatform> supportedPlatforms;

  @override
  Widget build(BuildContext context) {
    return ChoiceButtons<FlutterPlatform>(
      values: FlutterPlatform.values,
      selected: selectedPlatform,
      icon: (platform) => SvgIcon(platform.iconAsset),
      isAvailable: supportedPlatforms.contains,
      label: (platform) => AppStrings.platformLabel(
        platform.displayName,
        configured: supportedPlatforms.contains(platform),
      ),
      onSelected: onPlatformSelected,
    );
  }
}
