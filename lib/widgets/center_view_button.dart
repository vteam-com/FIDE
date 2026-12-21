import 'package:fide/constants/app_strings.dart';
import 'package:fide/providers/center_view.dart';
import 'package:fide/providers/panel_actions.dart';
import 'package:fide/widgets/compact_icon_button.dart';
import 'package:fide/widgets/secondary_button.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The button showing a [CenterView] in the center panel, such as Show
/// Architecture, its glyph the view's own: the one way a panel, a row or
/// a dialog leads to a center view.
class CenterViewButton extends ConsumerWidget {
  /// Creates the button showing [view], a compact icon button; labeled
  /// when [isLabeled] (among a dialog's buttons), the dialog then closed
  /// first, as the view shows under it.
  const CenterViewButton(this.view, {super.key, this.isLabeled = false});

  /// Whether the button names the view beside its glyph.
  final bool isLabeled;

  /// The view shown.
  final CenterView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final label = AppStrings.showView(view.label);
    if (isLabeled) {
      return SecondaryButton(
        icon: view.icon,
        label: label,
        onPressed: () {
          Navigator.of(context).pop();
          showCenterView(ref.read, view);
        },
      );
    }
    return CompactIconButton(
      icon: view.icon,
      tooltip: label,
      onPressed: () => showCenterView(ref.read, view),
    );
  }
}
