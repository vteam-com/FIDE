import 'package:fide/constants/constants.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/widgets/badge_status.dart';
import 'package:fide/widgets/truncated_text.dart';
import 'package:material_ui/material_ui.dart';

/// The top row of every full page and screen (the project overview, the
/// center pages, Welcome, Settings, New Flutter Project): its [logo], then
/// its [title] with an optional [badge], a [subTitle] or [subWidget] under
/// it, then compact [actions] such as refresh and close.
///
/// The header shows large, the hero of its page, while it has
/// [AppSize.heroHeaderMinWidth]; narrower, such as the overview in a side
/// panel, it shrinks to a panel's header.
class PageHeader extends StatelessWidget {
  /// Creates the header for the page titled [title].
  const PageHeader({
    super.key,
    required this.title,
    this.logo,
    this.badge,
    this.subTitle,
    this.subWidget,
    this.actions = const [],
  });

  /// Buttons at the end of the row, usually `CompactIconButton`s.
  final List<Widget> actions;

  /// A tag right of [title], such as a version; none when null.
  final String? badge;

  /// Shown left of [title], scaled to the header's logo size; FIDE's own
  /// logo when null.
  final Widget? logo;

  /// Line under [title], such as a count or a description; none when null.
  final String? subTitle;

  /// Widget under [title], after [subTitle], such as a path; none when null.
  final Widget? subWidget;

  /// The page name.
  final String title;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isHero = constraints.maxWidth >= AppSize.heroHeaderMinWidth;
        return Row(
          spacing: AppSpacing.tiny,
          children: [
            Expanded(
              child: Row(
                spacing: isHero ? AppSpacing.huge : AppSpacing.medium,
                children: [
                  _logo(isHero),
                  Expanded(child: _titles(context, isHero)),
                ],
              ),
            ),
            ...actions,
          ],
        );
      },
    );
  }

  /// [logo] scaled into the header's square, large when [isHero].
  Widget _logo(bool isHero) {
    final size = isHero ? AppSize.heroLogoHeight : AppSize.headerLogo;
    return SizedBox.square(
      dimension: size,
      // A plain Icon logo takes the full square too
      child: IconTheme.merge(
        data: IconThemeData(size: size),
        child: FittedBox(child: logo ?? Image.asset('assets/app.png')),
      ),
    );
  }

  /// [title] with its [badge], then [subTitle] and [subWidget].
  Widget _titles(BuildContext context, bool isHero) {
    final badge = this.badge;
    final subTitle = this.subTitle;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.micro,
      children: [
        Row(
          spacing: AppSpacing.medium,
          children: [
            Flexible(
              child: TruncatedText(
                title,
                style: isHero
                    ? AppTextStyle.display
                    : AppTextStyle.captionStrong,
              ),
            ),
            if (badge != null)
              BadgeStatus.tone(StatusTone.neutral, text: badge, large: isHero),
          ],
        ),
        if (subTitle != null)
          TruncatedText(
            subTitle,
            style: AppTextStyle.secondary(context),
            maxLines: AppMetric.panelHeaderSubtitleMaxLines,
          ),
        ?subWidget,
      ],
    );
  }
}
