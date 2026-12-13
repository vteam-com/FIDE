import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/overview_measure.dart';
import 'package:fide/models/overview_measure_kind.dart';
import 'package:fide/models/strings_view.dart';
import 'package:fide/models/test_view.dart';
import 'package:fide/providers/center_view.dart';
import 'package:fide/providers/left_panel_tab.dart';
import 'package:fide/providers/overview_navigation.dart';
import 'package:fide/theme/app_theme.dart';
import 'package:fide/widgets/compact_icon_button.dart';
import 'package:fide/widgets/status_tone_style.dart';
import 'package:fide/widgets/tree_row.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// An [OverviewMeasure] as one [TreeRow] of the project overview, as an
/// `IssueRow` shows an issue: its tone's icon, its name, score and facts,
/// in its tone's color while worth a look, and a Review button opening
/// the view or tab reviewing it in full, as clicking the row does.
class OverviewMeasureRow extends ConsumerWidget {
  /// Creates the row of [measure].
  const OverviewMeasureRow(this.measure, {super.key});

  /// The measure shown.
  final OverviewMeasure measure;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kind = measure.kind;
    final tone = measure.tone;
    void review() => reviewOverviewMeasure(ref.read, kind);
    return TreeRow(
      icon: Icon(
        tone.icon,
        color: AppTheme.readable(tone.color, Theme.of(context).colorScheme),
      ),
      name: measure.label,
      nameStyle: measure.isGood ? null : tone.toned(context, AppTextStyle.body),
      // The whole line, should the row be too narrow for it
      note: measure.label,
      onTap: review,
      actions: [
        CompactIconButton(
          icon: _iconOf(kind),
          tooltip: AppStrings.review,
          onPressed: review,
        ),
      ],
    );
  }

  /// The glyph of the view or tab reviewing a measure of [kind].
  static IconData _iconOf(OverviewMeasureKind kind) => switch (kind) {
    OverviewMeasureKind.quality => TestView.quality.icon,
    OverviewMeasureKind.coverage => TestView.coverage.icon,
    OverviewMeasureKind.spelling => StringsView.spelling.icon,
    OverviewMeasureKind.localization => StringsView.localization.icon,
    OverviewMeasureKind.packages => LeftPanelTab.packages.icon,
    OverviewMeasureKind.accessibility => CenterView.accessibility.icon,
    OverviewMeasureKind.architecture => CenterView.architecture.icon,
    OverviewMeasureKind.appIcons => CenterView.appIcons.icon,
    OverviewMeasureKind.platforms => LeftPanelTab.run.icon,
  };
}
