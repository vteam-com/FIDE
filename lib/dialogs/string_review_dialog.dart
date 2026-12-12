import 'package:fcheck/fcheck.dart' as fcheck;
import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/hardcoded_string.dart';
import 'package:fide/models/hardcoded_string_role.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/models/string_review.dart';
import 'package:fide/widgets/app_checkbox.dart';
import 'package:fide/widgets/compact_icon_button.dart';
import 'package:fide/widgets/compact_text_button.dart';
import 'package:fide/widgets/location_row.dart';
import 'package:fide/widgets/message_box.dart';
import 'package:fide/widgets/panel_scroll_view.dart';
import 'package:fide/widgets/primary_button.dart';
import 'package:fide/widgets/quick_fix_icon.dart';
import 'package:fide/widgets/section_title.dart';
import 'package:fide/widgets/status_tone_style.dart';
import 'package:material_ui/material_ui.dart';

/// The body of the dialog showing a project's hardcoded strings grouped
/// by role, each string with
/// the use that decided it and a link to its code, and each group with
/// its actions: FIDE's fixes matching the role for the strings they can
/// take, checked one by one, and the AI for the others, such as
/// fragments or strings without a `BuildContext`.
///
/// What each fix makes of each string is worked out once when the dialog
/// opens, and only the rows in view are built, so checking a string stays
/// quick with thousands of them.
class StringReviewDialog extends StatefulWidget {
  /// Creates the body reviewing [review], opening a string's code
  /// through [onOpen].
  const StringReviewDialog({
    super.key,
    required this.review,
    required this.onOpen,
  });

  /// Opens a string's code in the editor, once the dialog is closed.
  final void Function(HardcodedString) onOpen;

  /// The strings and what each fix would do.
  final StringReview review;

  @override
  State<StringReviewDialog> createState() => _StringReviewDialogState();

  /// Shows the dialog; resolves to the picked fix and strings, null when
  /// closed or left to open a string's code with [onOpen].
  static Future<StringReviewChoice?> show(
    BuildContext context,
    StringReview review, {
    required void Function(HardcodedString) onOpen,
  }) {
    final total = fcheck.HardcodedStringRole.values.fold(
      0,
      (sum, role) => sum + review.withRole(role).length,
    );
    return MessageBox.showDetails<StringReviewChoice>(
      context,
      title: const Text('Hardcoded Strings'),
      count: total,
      content: StringReviewDialog(review: review, onOpen: onOpen),
      scrollable: false,
    );
  }
}

class _StringReviewDialogState extends State<StringReviewDialog> {
  /// Strings by role, the empty roles left out.
  late final Map<fcheck.HardcodedStringRole, List<HardcodedString>> _byRole = {
    for (final role in fcheck.HardcodedStringRole.values)
      if (widget.review.withRole(role) case final strings
          when strings.isNotEmpty)
        role: strings,
  };

  /// Checked strings: those a fix of their group can take, but those of
  /// unknown role.
  late final Set<HardcodedString> _selected = {
    for (final MapEntry(key: role, value: strings) in _byRole.entries)
      if (role != fcheck.HardcodedStringRole.unknown)
        ...strings.where(_isFixable),
  };

  /// What the fixes of its group make of each string, worked out once.
  late final Map<HardcodedString, StringVerdict> _verdicts = widget.review
      .verdictsOn(_byRole.values.expand((strings) => strings));

  @override
  Widget build(BuildContext context) {
    // A section per group: its heading, strings and row of actions, each
    // built as it scrolls into view; the dialog sets the width
    return PanelScrollView.builder(
      inDialog: true,
      sections: [
        [
          (context) => Text(
            AppStrings.stringReviewIntro,
            style: AppTextStyle.secondary(context),
          ),
        ],
        for (final MapEntry(key: role, value: strings) in _byRole.entries)
          [
            (context) => _heading(context, role, strings),
            for (final string in strings)
              (context) => _spaced(_row(context, string)),
            (_ /*context*/) => _spaced(_actions(role, strings)),
          ],
      ],
    );
  }

  /// The button applying [fix], or the AI when null, to [strings], its
  /// tooltip telling how many.
  Widget _action({
    required IconData icon,
    required String label,
    required StringFix? fix,
    required List<HardcodedString> strings,
  }) => Tooltip(
    // How many it takes goes in the tooltip, the label naming the action
    message: AppStrings.appliesToStrings(strings.length.localized),
    child: PrimaryButton(
      icon: icon,
      label: label,
      onPressed: strings.isEmpty
          ? null
          : () => Navigator.of(context).pop((fix: fix, strings: strings)),
    ),
  );

  /// The actions that can take some of [strings] of [role]: each fix of
  /// the group on the checked strings it can take, and the AI on those no
  /// fix can.
  Widget _actions(
    fcheck.HardcodedStringRole role,
    List<HardcodedString> strings,
  ) {
    final forAi = strings.where((string) => !_isFixable(string)).toList();
    return Wrap(
      spacing: AppSpacing.medium,
      runSpacing: AppSpacing.medium,
      children: [
        for (final fix in StringReview.fixesFor(role))
          if (strings.any((string) => _verdicts[string]!.canTake(fix)))
            _action(
              icon: fix.quickFix.icon,
              label: fix.label,
              fix: fix,
              strings: [
                for (final string in strings)
                  if (_selected.contains(string) &&
                      _verdicts[string]!.canTake(fix))
                    string,
              ],
            ),
        if (forAi.isNotEmpty)
          _action(
            icon: AppIcon.ai,
            label: AppStrings.fixWithAi,
            fix: null,
            strings: forAi,
          ),
      ],
    );
  }

  /// The heading of the group of [strings] of [role]: its title with the
  /// buttons checking them all or none, and why they are in it.
  Widget _heading(
    BuildContext context,
    fcheck.HardcodedStringRole role,
    List<HardcodedString> strings,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: AppSpacing.tiny,
    children: [
      SectionTitle(
        role.label,
        count: strings.length,
        action: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CompactTextButton(
              label: 'Select All',
              onPressed: () =>
                  setState(() => _selected.addAll(strings.where(_isFixable))),
            ),
            CompactTextButton(
              label: 'Select None',
              onPressed: () => setState(() => _selected.removeAll(strings)),
            ),
          ],
        ),
      ),
      Text(role.explanation, style: AppTextStyle.secondary(context)),
    ],
  );

  /// Whether a fix of its group can take [string]; the AI fixes the
  /// others.
  bool _isFixable(HardcodedString string) => _verdicts[string]!.isFixable;

  /// [string] as a [LocationRow]: when a fix of its group can take it,
  /// its checkbox, which a tap on the row toggles, and Open in FIDE among
  /// its actions; else the AI's mark, a tap opening its code; then its
  /// text, file and line, and under them the use that decided its role
  /// and why no fix of the group can take it.
  Widget _row(BuildContext context, HardcodedString string) {
    final secondary = AppTextStyle.secondary(context);
    final verdict = _verdicts[string]!;
    final isFixable = verdict.isFixable;
    // Reasons only where no fix of the group can take the string
    final reasons = isFixable ? const <String>[] : verdict.reasons;
    final isSelected = _selected.contains(string);
    void open() {
      Navigator.of(context).pop();
      widget.onOpen(string);
    }

    void toggle() => setState(
      () => isSelected ? _selected.remove(string) : _selected.add(string),
    );
    final row = LocationRow(
      icon: isFixable
          ? Tooltip(
              message: isSelected ? AppStrings.unselect : AppStrings.select,
              child: AppCheckbox(value: isSelected, onChanged: (_) => toggle()),
            )
          : const Icon(AppIcon.ai),
      name: '"${string.message.text}"',
      path: string.path,
      line: string.line,
      actions: [
        if (isFixable)
          CompactIconButton(
            // File menus' Open in FIDE, at the string's line: the glyph and
            // name FileAction.open draws from, which a dialog, below
            // widget_services in the layers, can't import
            icon: AppIcon.openInFide,
            tooltip: AppStrings.openInFide,
            onPressed: open,
          ),
      ],
      onTap: isFixable ? toggle : open,
    );
    if (string.evidence.isEmpty && reasons.isEmpty) return row;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        row,
        Padding(
          // Under the string's text, past its checkbox or mark
          padding: EdgeInsetsDirectional.only(
            start:
                AppPadding.listItem.left +
                (isFixable ? AppSize.compactControl : AppIconSize.medium) +
                AppSpacing.tiny,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (string.evidence.isNotEmpty)
                Text(string.evidence, style: secondary),
              for (final reason in reasons)
                Text(reason, style: StatusTone.warning.toned(context)),
            ],
          ),
        ),
      ],
    );
  }

  /// [child] one small gap under the item before it in its group.
  Widget _spaced(Widget child) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.tiny),
    child: child,
  );
}
