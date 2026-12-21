import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/search_options.dart';
import 'package:fide/widgets/compact_toggle_button.dart';
import 'package:material_ui/material_ui.dart';

/// The Match Case and Match Whole Word toggles of a search field, showing
/// [options] and passing [onChanged] the options a toggle sets.
class SearchToggleIcons extends StatelessWidget {
  /// Creates the toggles of [options].
  const SearchToggleIcons({
    super.key,
    required this.options,
    required this.onChanged,
  });

  /// Receives the options once a toggle changes them.
  final ValueChanged<SearchOptions> onChanged;

  /// The options shown.
  final SearchOptions options;

  @override
  Widget build(BuildContext context) {
    final SearchOptions(:matchCase, :wholeWord) = options;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.medium,
      children: [
        CompactToggleButton(
          isOn: matchCase,
          icon: matchCase ? Icons.text_fields : Icons.text_fields_outlined,
          tooltip: EditorStrings.matchCase,
          onChanged: (value) => onChanged(options.copyWith(matchCase: value)),
        ),
        CompactToggleButton(
          isOn: wholeWord,
          icon: wholeWord ? Icons.format_quote : Icons.format_quote_outlined,
          tooltip: EditorStrings.matchWholeWord,
          onChanged: (value) => onChanged(options.copyWith(wholeWord: value)),
        ),
      ],
    );
  }
}
