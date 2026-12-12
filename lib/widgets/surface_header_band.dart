import 'package:fide/constants/constants.dart';
import 'package:fide/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

/// The filled band heading an outlined box (a section, a diff), its
/// [child] inset by the section header padding, on
/// [AppTheme.headerFill]: a step above its panel, never the workspace
/// gradient's tone.
class SurfaceHeaderBand extends StatelessWidget {
  /// Creates the band around [child].
  const SurfaceHeaderBand({super.key, required this.child});

  /// The band's content, such as a title row.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppTheme.headerFill(Theme.of(context).colorScheme),
      child: Padding(padding: AppPadding.header, child: child),
    );
  }
}
