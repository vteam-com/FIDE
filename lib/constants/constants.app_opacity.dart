part of 'constants.dart';

/// Shared opacity values for emphasis, muted states, and overlays.
class AppOpacity {
  static const double faint = 0.4;
  static const double subtle = 0.1;

  /// Fill of the row under the pointer: the most a fill can darken the
  /// light theme's surfaces with primary text still reading at AA.
  static const double hover = 0.05;
  static const double selected = 0.2;
  static const double divider = 0.3;
  static const double muted = 0.6;

  /// Primary tint over the panel surface at the light workspace gradient's
  /// core, darkening it to a blue: as dark as the title bar's and the
  /// settings' dim text allows, reading at AA on it.
  static const double workspaceGlowLight = 0.44;

  /// Primary tint over the panel surface at the dark workspace gradient's
  /// core, brightening it to a blue the title bar's dim text still reads
  /// on at AA.
  static const double workspaceGlowDark = 0.32;

  /// Primary tint over the panel surface at the light workspace gradient's
  /// edge: as far in lightness from the panels as the dark theme's edge,
  /// so the gaps between islands show as plainly in both themes.
  static const double workspaceEdgeLight = 0.3;

  /// Primary tint over the panel surface at the dark workspace gradient's
  /// edge: enough for the gaps between islands, the splitters, to stand
  /// out from the panels everywhere, far from the glow too.
  static const double workspaceEdgeDark = 0.22;

  /// Primary tint over the panel's container tone in a section's header
  /// band: one step from the panel, so the header belongs to its box, and
  /// a cool hue apart from the neutral body, far below the workspace
  /// gradient so it never reads as a gap.
  static const double headerTint = 0.06;

  /// The modified image faded under the changed-pixel mask of an image
  /// diff's Difference mode, so the mask stands out but keeps its context.
  static const double imageDiffBase = 0.3;

  /// Tint of a deleted or added line in a side-by-side diff: strong enough
  /// to see at a glance in both themes, the code and its dimmed line
  /// number still reading at AA on it.
  static const double diffLine = 0.25;

  /// Tint laid over [diffLine] on the characters changed within a modified
  /// diff line, so they stand out, the code still reading at AA.
  static const double diffChange = 0.2;

  /// Where an image diff's Swipe divider and Onion fade start: halfway.
  static const double imageDiffHalfway = 0.5;

  const AppOpacity._();
}
