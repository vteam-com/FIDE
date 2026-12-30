part of 'constants.dart';

/// Reusable `EdgeInsets` presets for consistent widget padding and margins.
class AppPadding {
  static const EdgeInsets listItem = EdgeInsets.symmetric(
    horizontal: AppSpacing.medium,
    vertical: AppSpacing.micro,
  );

  /// Inset of a tag's text from its border, its text in a tight line
  /// height, so the gap reads even all around and a descender (`g` in
  /// `Breaking`) stays inside.
  static const EdgeInsets badge = EdgeInsets.symmetric(
    horizontal: AppSpacing.tiny,
    vertical: AppSpacing.micro,
  );

  /// Inset of the strip atop a panel (`HeaderBar`, at least
  /// [AppSize.panelHeaderHeight] tall) or a section (`SurfaceHeaderBand`,
  /// at least [AppSize.sectionHeaderHeight]).
  static const EdgeInsets header = EdgeInsets.symmetric(
    horizontal: AppSpacing.medium,
    vertical: AppSpacing.tiny,
  );

  /// Inset of a full screen's content (welcome, create project, loading).
  static const EdgeInsets screen = EdgeInsets.all(AppSpacing.huge);

  /// Inset of a full view's or overlay's content from its edges.
  static const EdgeInsets pageContent = EdgeInsets.all(AppSpacing.xLarge);

  static const EdgeInsets selectedBadgeMargin = EdgeInsets.only(
    left: AppSpacing.tiny,
  );

  /// Inset of a message from what surrounds it: a message bar's margin,
  /// the editor header's Unsaved Changes note.
  static const EdgeInsets message = EdgeInsets.symmetric(
    horizontal: AppSpacing.xLarge,
    vertical: AppSpacing.medium,
  );

  /// Inset of a side panel's content, such as its header bar, from the
  /// panel's edges; its stacked sections take [panelSections].
  static const EdgeInsets panelContent = EdgeInsets.all(AppSpacing.large);

  /// Inset of a side panel's stacked sections from its edges, and of a
  /// section's content from its card: a section gap above and below, as
  /// between the sections, and the content padding at the sides, where a
  /// side panel has no width to spare.
  static const EdgeInsets panelSections = EdgeInsets.symmetric(
    horizontal: AppSpacing.large,
    vertical: AppSpacing.sectionGap,
  );

  /// Inset of a box's content when the box sits inside another box, such
  /// as a section in a card: tighter than [panelSections] and
  /// [panelContent], as the outer box's inset already parts it from the
  /// panel, so nested boxes show more of their content.
  static const EdgeInsets nestedBox = compact;

  /// Inset of small content needing little room: a drag's feedback card,
  /// a caption under a canvas, and a box inside another ([nestedBox]).
  static const EdgeInsets compact = EdgeInsets.all(AppSpacing.medium);

  /// Inset of the title bar's content from the window's sides.
  static const EdgeInsets titleBar = EdgeInsets.symmetric(
    horizontal: AppSpacing.medium,
  );

  /// Inset of a chip's or a segment's label, such as `ChoiceButtons`'.
  static const EdgeInsets chipLabel = EdgeInsets.symmetric(
    horizontal: AppSpacing.medium,
  );

  const AppPadding._();
}
