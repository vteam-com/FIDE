part of 'constants.dart';

/// Shared numeric size values used for dimensions and fixed layout widths.
class AppSize {
  static const double titleBarHeight = 40;

  /// Height of the strip atop each panel (the side panels' tab bars, the
  /// editor header), so the three line up.
  static const double panelHeaderHeight = titleBarHeight;

  /// Height of a side panel's tab, leaving the strip room for the
  /// selected tab's underline.
  static const double panelTabHeight =
      panelHeaderHeight - AppBorderWidth.medium;

  /// Height of a `SubTabBar`'s tab, as tall as the [control] beside it
  /// with its underline.
  static const double subTabHeight = control - AppBorderWidth.medium;

  /// Every control inside a row, a header or a toolbar: icon buttons,
  /// compact text buttons, menu buttons and one-of-N pickers.
  static const double compactControl = 24;

  /// Every standalone control: filled and outlined buttons, task buttons
  /// and text fields.
  static const double control = 32;

  /// Least height of a list or tree row: a [compactControl] in its
  /// `actions` with a hairline of room, so rows with and without buttons
  /// are equally tall.
  static const double rowHeight = compactControl + AppSpacing.tiny;

  /// Least height of the band heading a section or a diff
  /// (`SurfaceHeaderBand`): a [compactControl] with the header's inset, so
  /// sections with and without buttons are headed alike.
  static const double sectionHeaderHeight = compactControl + AppSpacing.medium;
  static const double terminalDefaultHeight = 200;
  static const double terminalMinHeight = 100;

  /// Tallest the bottom panel can be dragged.
  static const double bottomPanelMaxHeight = 800;

  /// Height the bottom panel always leaves the editor above it, enough for
  /// its header, find bar, status bar and a few lines.
  static const double editorMinHeight = 240;

  /// Width expanded side panels always leave the editor between them.
  static const double editorMinWidth = 320;
  static const double detailLabelWidth = 90;
  static const double diffLineNumberWidth = 40;

  /// Width of the `−` / `+` mark after a diff line's number, the gap
  /// between the number and the code.
  static const double diffMarkWidth = AppSpacing.large;

  /// Size of the progress ring around a task's button.
  static const double actionButtonRing = control;

  /// Size of the progress ring around a side panel tab's icon while the
  /// panel's work runs.
  static const double panelTabRing =
      AppIconSize.panelHeader + AppSpacing.medium;

  /// Height a panel's list takes where nothing bounds it.
  static const double panelFallbackHeight = 600;
  static const double macWindowControlsSpacing = 80;
  static const double desktopWindowControlsSpacing = 120;

  /// Size of the main window at launch.
  static const Size initialWindowSize = Size(1440, 900);

  /// Smallest the main window can be resized to.
  static const Size minWindowSize = Size(800, 600);
  static const double diffHeaderDividerHeight = 16;

  /// Height of one diff row while lines don't wrap, the least a wrapped
  /// row takes: a line of code (`AppTextStyle.code`) with room around it,
  /// denser than [rowHeight], as a diff reads as code, not as a list.
  static const double diffRowHeight = 20;

  /// Width of the gutter between a diff's sides holding each change's
  /// Discard Change button, as wide as a row is tall.
  static const double diffGutterWidth = diffRowHeight;

  /// Width of the gutter between a diff's sides once each change offers
  /// Stage Change beside Discard Change.
  static const double diffStagingGutterWidth = diffGutterWidth * 2;

  /// Height of the Performance pane's chart of frame times.
  static const double frameChartHeight = 64;

  /// Width of the strip beside a diff that maps its changed lines.
  static const double diffMinimapWidth = 12;

  /// Least height of a change's mark in the diff minimap, so a one-line
  /// change in a long file stays visible.
  static const double diffMinimapMinMark = 2;

  /// Gap between workspace panel islands and around the workspace edge.
  static const double islandGap = AppSpacing.medium;
  static const double splitterThickness = islandGap;
  static const double splitterGripLength = 40;
  static const double splitterGripThickness = 4;

  /// Least height a drag of `SplitPanes`' splitter leaves each of the two
  /// open panes beside it, as the terminal keeps below the editor.
  static const double splitPaneMinHeight = terminalMinHeight;
  static const double heroLogoHeight = 100;

  /// The project's app icon leading a compact `PageHeader`, about as
  /// tall as its title and a subtitle line: an image, not a glyph.
  static const double headerLogo = 32;

  /// The illustration of an empty or error state, larger than any glyph.
  static const double emptyStateIllustration = 48;
  static const double cardWidth = 260;

  /// Narrowest the project header draws hero-sized: the width of two
  /// overview cards side by side, as a `CardGrid` lays them out.
  static const double heroHeaderMinWidth = cardWidth * 2 + AppSpacing.xLarge;
  static const double appIconPreview = 64;
  static const double appIconSlot = 72;
  static const double appIconSlotMinDrawn = 16;
  static const double transparencySquare = 6;
  static const double compactTextButtonMinWidth = 50;

  /// Height of one completion in the code editor's list: a tree row, as
  /// the outline draws its symbols, with room around it.
  static const double completionRowHeight = rowHeight;
  static const double initialSidePanelWidth = 300;

  /// Narrowest the left and right panels can be dragged.
  static const double minSidePanelWidth = 150;

  /// Widest the left and right panels can be dragged.
  static const double maxSidePanelWidth = 900;

  /// Width of a column of content read at a glance: the New Flutter
  /// Project wizard, the Go to File palette, the narrowest dialog and a
  /// message bar.
  static const double contentWidth = 600;

  /// Width of the welcome and settings screens' content, wider than
  /// [contentWidth] for the recent projects' paths and the settings'
  /// rows.
  static const double welcomeContentWidth = 700;

  /// Widest a rendered document gets, such as a Markdown file in the
  /// editor, so its lines stay readable in a wide window.
  static const double documentMaxWidth = 900;

  /// Width of a menu listing files by path, such as the editor's open
  /// files; longer paths shorten their folders.
  static const double fileMenuWidth = 400;

  /// Most height of a long list, such as one inside a side panel's
  /// section, the Go to File palette's results or a console in a section,
  /// which scrolls past it, so the list never pushes the content around
  /// it out of view.
  static const double sectionListMaxHeight = 400;

  /// Widest those dialogs grow, so their lines stay easy to read on a
  /// large screen.
  static const double dialogMaxWidth = 1000;

  /// Share of the window's width those dialogs take between
  /// [contentWidth] and [dialogMaxWidth].
  static const double dialogWidthFactor = 0.6;

  /// Width of an issue's best practice and findings dialog, and of the
  /// dialogs following it (a blocking task, a string review): a share of
  /// the window, from [contentWidth] to [dialogMaxWidth], so a large
  /// screen shows the findings' lines whole.
  static double dialogWidth(BuildContext context) =>
      (MediaQuery.sizeOf(context).width * dialogWidthFactor).clamp(
        contentWidth,
        dialogMaxWidth,
      );

  /// Widest a message bar grows, centered at the bottom of the window:
  /// as wide as the narrowest dialog, never across the whole screen.
  static const double messageMaxWidth = contentWidth;

  /// Width of a slider in a toolbar, such as an image diff's Swipe
  /// divider or the audio editor's speed.
  static const double compactSliderWidth = 160;

  /// Width of the audio editor's trim handles and playhead.
  static const double audioMarkerWidth = 2;

  /// Width of the architecture view's Find File box.
  static const double architectureFindWidth = 220;

  const AppSize._();
}
