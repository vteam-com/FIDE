import 'package:fide/providers/center_view.dart';
import 'package:fide/widget_services/analysis_refresh_button.dart';
import 'package:fide/widget_services/center_view_close_button.dart';
import 'package:fide/widgets/page_header.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The [PageHeader] of a center page reviewing one analysis, such as the
/// app icons or the color contrast: the [view]'s icon and name, the
/// [subTitle] summing up what it found, then Refresh, reading [analysis]
/// again, and Close.
class CenterPageHeader extends StatelessWidget {
  /// Creates the header of [view], refreshing [analysis].
  const CenterPageHeader(
    this.view, {
    super.key,
    required this.analysis,
    this.subTitle,
  });

  /// The analysis the page shows, which its Refresh reads again.
  final FutureProvider<Object?> analysis;

  /// What the page found, in one line; none when null.
  final String? subTitle;

  /// The center view the page is.
  final CenterView view;

  @override
  Widget build(BuildContext context) => PageHeader(
    title: view.label,
    subTitle: subTitle,
    logo: Icon(view.icon),
    actions: [AnalysisRefreshButton(analysis), const CenterViewCloseButton()],
  );
}
