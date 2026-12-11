import 'package:fide/constants/app_strings.dart';
import 'package:fide/widgets/secondary_button.dart';
import 'package:material_ui/material_ui.dart';

/// The Review action of a card summing up what a view or a tab shows in
/// full, such as the overview's Packages or Coverage cards: opens that
/// destination, showing its glyph.
class ReviewButton extends StatelessWidget {
  /// Creates the button opening the destination whose glyph is [icon].
  const ReviewButton({super.key, required this.icon, required this.onPressed});

  /// The glyph of the view or tab the button opens.
  final IconData icon;

  /// Opens the destination.
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SecondaryButton(
      icon: icon,
      label: AppStrings.review,
      onPressed: onPressed,
    );
  }
}
