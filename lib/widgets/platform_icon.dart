import 'package:fide/models/flutter_platform.dart';
import 'package:fide/widgets/choice_buttons.dart';
import 'package:fide/widgets/svg_icon.dart';
import 'package:material_ui/material_ui.dart';

/// The bundled SVG icon of [platform], green when the project
/// [isSupported] it, dimmed when not, as the Run tab's platform picker
/// tells it ([ChoiceButtons.availabilityColor]).
class PlatformIcon extends StatelessWidget {
  /// Creates the icon of [platform].
  const PlatformIcon({
    super.key,
    required this.platform,
    required this.size,
    required this.isSupported,
  });

  /// Whether the project has a folder for [platform].
  final bool isSupported;

  /// The platform drawn.
  final FlutterPlatform platform;

  /// Width and height of the icon.
  final double size;

  @override
  Widget build(BuildContext context) {
    return IconTheme.merge(
      data: IconThemeData(
        size: size,
        color: ChoiceButtons.availabilityColor(
          Theme.of(context).colorScheme,
          isAvailable: isSupported,
        ),
      ),
      child: SvgIcon(platform.iconAsset),
    );
  }
}
