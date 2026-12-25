// ignore: fcheck_dead_code

import 'package:fide/constants/constants.dart';
import 'package:fide/models/wcag_color.dart';
import 'package:material_ui/material_ui.dart';
import 'package:re_highlight/styles/atom-one-dark.dart';
import 'package:re_highlight/styles/atom-one-light.dart';

/// Represents `AppTheme`.
class AppTheme {
  // Single seed color for consistent theming
  static const Color _seedColor = Colors.blue;

  /// How the scheme's palettes grow from [_seedColor]: Material's vibrant
  /// variant, the seed's blue kept for the primary and its colors livelier
  /// than the default's pastels, the surfaces staying cool, apart from the
  /// status colors.
  static const DynamicSchemeVariant _schemeVariant =
      DynamicSchemeVariant.vibrant;

  /// Text and glyphs drawn on [fill], such as a badge, a message or a red
  /// Stop button: white, the same on every fill, unless white falls short
  /// of [minTextContrast] there, as on the warning orange, then black.
  static Color onFill(Color fill) =>
      contrast(Colors.white, fill) >= minTextContrast
      ? Colors.white
      : Colors.black;

  /// The shape of every control and box: a rounded rectangle with the
  /// box corner, never a stadium.
  static const RoundedRectangleBorder boxShape = RoundedRectangleBorder(
    borderRadius: AppRadius.box,
  );

  /// Every control as drawn, on every platform: no touch target padding
  /// around a button, a segment or a checkbox, which Material 3
  /// Expressive's buttons would add whatever the theme's
  /// [ThemeData.materialTapTargetSize], so every button theme sets it too.
  static const MaterialTapTargetSize _tapTargetSize =
      MaterialTapTargetSize.shrinkWrap;

  /// The style shared by the filled, outlined and text buttons: Material 3
  /// Expressive's extra small size, the standalone control height, in its
  /// square shape, whose corners close from the large radius to the box's
  /// as it is pressed, never a stadium.
  static const ButtonStyle _buttonStyle = ButtonStyle(
    sizeVariant: ButtonSizeVariant.xSmall,
    shapeVariant: ButtonShapeVariant.square,
    minimumSize: WidgetStatePropertyAll(Size(AppSize.control, AppSize.control)),
    padding: WidgetStatePropertyAll(
      EdgeInsets.symmetric(horizontal: AppSpacing.large),
    ),
    iconSize: WidgetStatePropertyAll(AppIconSize.medium),
    tapTargetSize: _tapTargetSize,
    visualDensity: VisualDensity.standard,
  );

  /// Builds the shared theme configuration used by both theme modes.
  static ThemeData _buildTheme(Brightness brightness) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: _seedColor,
      brightness: brightness,
      dynamicSchemeVariant: _schemeVariant,
    );
    // One color for every line: dividers, header strips, box and popup
    // outlines
    final lineColor = colorScheme.outline.withValues(alpha: AppOpacity.divider);
    // One shape for every menu, the menu bar's and the popups' alike: the
    // box corner, outlined in the line color
    final menuShape = RoundedRectangleBorder(
      borderRadius: AppRadius.box,
      side: BorderSide(color: lineColor, width: AppBorderWidth.thin),
    );
    final base = ThemeData.from(colorScheme: colorScheme, useMaterial3: true);
    final choiceGlyph = WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.selected)
          ? onFill(colorScheme.primary)
          : colorScheme.onSurface,
    );
    return base.copyWith(
      textTheme: AppTextStyle.textTheme(base.textTheme),
      // An icon given no size takes the default, not Flutter's 24 px
      iconTheme: base.iconTheme.copyWith(size: AppIconSize.medium),
      // Segments and checkboxes as drawn, as every button
      materialTapTargetSize: _tapTargetSize,
      // One shape and height for every labeled button, in Material 3
      // Expressive's style: its shape answering a press, the standalone
      // control height, the body text
      filledButtonTheme: const FilledButtonThemeData(
        style: _buttonStyle,
        variant: StyleVariant.material3Expressive,
      ),
      outlinedButtonTheme: const OutlinedButtonThemeData(
        style: _buttonStyle,
        variant: StyleVariant.material3Expressive,
      ),
      textButtonTheme: const TextButtonThemeData(
        style: _buttonStyle,
        variant: StyleVariant.material3Expressive,
      ),
      // Icon buttons in Material 3 Expressive's style too: round at rest,
      // their corners closing as they are pressed; each keeps its size
      iconButtonTheme: const IconButtonThemeData(
        style: ButtonStyle(tapTargetSize: _tapTargetSize),
        variant: StyleVariant.material3Expressive,
      ),
      // Progress in the current Material 3 look: rounded ends, a gap
      // between the progress and its track, a stop at the track's end
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        // Flutter's switch to its 2024 look, deprecated from the start as
        // it goes once that look is the default: remove it then
        // ignore: deprecated_member_use
        year2023: false,
      ),
      // One-of-N picks (`ChoiceButtons`): the picked segment filled in the
      // primary color, its glyph in [onFill], the others in full strength,
      // apart by the line every box has
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          shape: const WidgetStatePropertyAll(boxShape),
          side: WidgetStatePropertyAll(BorderSide(color: lineColor)),
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? colorScheme.primary
                : null,
          ),
          foregroundColor: choiceGlyph,
          iconColor: choiceGlyph,
        ),
      ),
      menuTheme: MenuThemeData(
        style: MenuStyle(
          shape: WidgetStatePropertyAll(menuShape),
          elevation: const WidgetStatePropertyAll(AppSpacing.medium),
        ),
      ),
      dialogTheme: const DialogThemeData(
        shape: RoundedRectangleBorder(borderRadius: AppRadius.islandBox),
        titleTextStyle: AppTextStyle.title,
      ),
      dividerColor: lineColor,
      dividerTheme: DividerThemeData(
        color: lineColor,
        thickness: AppBorderWidth.thin,
      ),
      // One look for every TabBar: full-width underline, primary when selected
      tabBarTheme: TabBarThemeData(
        labelColor: colorScheme.primary,
        unselectedLabelColor: colorScheme.onSurfaceVariant,
        indicatorColor: colorScheme.primary,
        indicatorSize: TabBarIndicatorSize.tab,
        labelStyle: AppTextStyle.captionStrong,
        unselectedLabelStyle: AppTextStyle.caption,
      ),
      cardTheme: const CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: boxShape,
      ),
      appBarTheme: const AppBarTheme(
        elevation: 0,
        centerTitle: false,
        titleTextStyle: AppTextStyle.title,
      ),
      // Every tooltip waits alike before showing, as the platform's do, so
      // moving the pointer across rows and buttons doesn't flash them
      tooltipTheme: const TooltipThemeData(
        waitDuration: AppDuration.tooltipWait,
      ),
      popupMenuTheme: PopupMenuThemeData(
        shape: menuShape,
        elevation: AppSpacing.medium,
      ),
      // Sliders in the current Material 3 look, sized for a toolbar: a
      // rounded track, a gap around a bar handle narrowing as it is dragged
      sliderTheme: SliderThemeData(
        // Flutter's switch to its 2024 look, deprecated from the start as
        // it goes once that look is the default: remove it then
        // ignore: deprecated_member_use
        year2023: false,
        trackHeight: AppSpacing.medium,
        thumbSize: WidgetStateProperty.resolveWith(
          (states) => Size(
            states.contains(WidgetState.pressed)
                ? AppBorderWidth.medium
                : AppSpacing.tiny,
            AppIconSize.large,
          ),
        ),
      ),
    );
  }

  /// Builds the application's light theme.
  static ThemeData get lightTheme {
    return _buildTheme(Brightness.light);
  }

  /// Builds the application's dark theme.
  static ThemeData get darkTheme {
    return _buildTheme(Brightness.dark);
  }

  /// The app's theme of [brightness], [lightTheme] or [darkTheme], built
  /// once: the theme a view animating from one to the other ends on, for
  /// a widget that reads its colors only once.
  static ThemeData of(Brightness brightness) =>
      brightness == Brightness.dark ? _dark : _light;

  /// [darkTheme], built once for [of].
  static final ThemeData _dark = darkTheme;

  /// [lightTheme], built once for [of].
  static final ThemeData _light = lightTheme;

  /// Least contrast ratio of text against its background, WCAG 2 level AA.
  static const double minTextContrast = WcagColor.minTextContrast;

  /// Least contrast ratio of an icon or other glyph that carries meaning
  /// against its background, WCAG 2 level AA for non-text content.
  static const double minGlyphContrast = WcagColor.minLargeContrast;

  /// Lightness [readable] moves a color by per step.
  static const double _lightnessStep = 0.05;

  /// [color] with its hue and saturation kept and its lightness moved,
  /// away from the surface, until text in it reaches [minTextContrast]
  /// on every surface of [colorScheme].
  ///
  /// The status colors are mid-dark shades: they read on light surfaces
  /// but not on dark ones, and some not on white either. Draw status text
  /// and glyphs straight on a surface in this color; badge fills keep the
  /// status color itself.
  static Color readable(Color color, ColorScheme colorScheme) =>
      // The surface tone closest to text colors, so text reads on all of
      // them: the darkest in light mode, the lightest in dark mode.
      _readableOn(color, colorScheme, [
        colorScheme.surfaceContainerHighest,
      ], minTextContrast);

  /// [color] made [readable] as a glyph drawn straight on the
  /// [workspaceColors] gradient, reaching [minGlyphContrast] on both its
  /// ends: a status glyph in the title bar, such as the debug toolbar's
  /// Play and Stop, as the gradient's glow can be darker than any surface.
  static Color glyphOnWorkspace(Color color, ColorScheme colorScheme) =>
      _readableOn(
        color,
        colorScheme,
        workspaceColors(colorScheme),
        minGlyphContrast,
      );

  /// [color] with its lightness moved, away from the surfaces of
  /// [colorScheme]'s brightness, until it reaches [minimum] on each of
  /// [backgrounds].
  static Color _readableOn(
    Color color,
    ColorScheme colorScheme,
    List<Color> backgrounds,
    double minimum,
  ) {
    final step = colorScheme.brightness == Brightness.dark
        ? _lightnessStep
        : -_lightnessStep;
    var hsl = HSLColor.fromColor(color);
    while (backgrounds.any(
      (background) => contrast(hsl.toColor(), background) < minimum,
    )) {
      final lightness = (hsl.lightness + step).clamp(0.0, 1.0);
      if (lightness == hsl.lightness) break;
      hsl = hsl.withLightness(lightness);
    }
    return hsl.toColor();
  }

  /// The code editor's syntax highlighting: the highlight.js Atom One
  /// theme of [theme]'s brightness with [AppTextStyle.codeTokens] layered
  /// on top, every color made [readable], as some of Atom One Light's are
  /// too pale to read.
  static Map<String, TextStyle> codeTheme(ThemeData theme) => {
    for (final MapEntry(:key, :value) in {
      ...(theme.brightness == Brightness.dark
          ? atomOneDarkTheme
          : atomOneLightTheme),
      ...AppTextStyle.codeTokens(theme),
    }.entries)
      key: switch (value.color) {
        final color? => value.copyWith(
          color: readable(color, theme.colorScheme),
        ),
        null => value,
      },
  };

  /// The WCAG contrast ratio between [a] and [b], from 1 to 21, as the
  /// color contrast analyzer measures a project's colors.
  static double contrast(Color a, Color b) =>
      WcagColor(a.toARGB32()).contrastWith(WcagColor(b.toARGB32()));

  /// The fill of the selected entry of a list, tree or grid.
  static Color selectedFill(BuildContext context) =>
      selectedFillIn(Theme.of(context).colorScheme);

  /// [selectedFill] in [colorScheme].
  static Color selectedFillIn(ColorScheme colorScheme) =>
      colorScheme.primaryContainer.withValues(alpha: AppOpacity.divider);

  /// The fill of the list, tree or grid entry under the pointer, neutral
  /// so it reads apart from [selectedFill].
  static Color hoverFill(BuildContext context) =>
      hoverFillIn(Theme.of(context).colorScheme);

  /// [hoverFill] in [colorScheme].
  static Color hoverFillIn(ColorScheme colorScheme) =>
      colorScheme.onSurface.withValues(alpha: AppOpacity.hover);

  /// The fill of a section's header band (`SurfaceHeaderBand`): the
  /// panel's container tone, lightly tinted with the primary color.
  static Color headerFill(ColorScheme colorScheme) => Color.alphaBlend(
    colorScheme.primary.withValues(alpha: AppOpacity.headerTint),
    colorScheme.surfaceContainer,
  );

  /// Radial gradient the workspace panel islands float on.
  ///
  /// The panels' surface tinted with the primary color, strongest in a
  /// glow at [center], the window's top center by default: the light
  /// theme's primary darkens it to a blue, the dark theme's brightens it,
  /// so the gaps between islands read clearly in both modes.
  static BoxDecoration workspaceBackground(
    BuildContext context, {
    Alignment center = Alignment.topCenter,
  }) {
    return BoxDecoration(
      gradient: RadialGradient(
        center: center,
        radius: AppGradient.workspaceRadius,
        colors: workspaceColors(Theme.of(context).colorScheme),
        stops: const [
          AppGradient.workspaceCoreStop,
          AppGradient.workspaceEdgeStop,
        ],
      ),
    );
  }

  /// The [workspaceBackground] gradient's two colors: its glow, then its
  /// edge.
  ///
  /// The title bar, the settings and the project overview draw straight
  /// on them, so both stay subtle enough for text and icons to read on
  /// either; the status colors' text doesn't, so it stays in boxes.
  static List<Color> workspaceColors(ColorScheme colorScheme) {
    final light = colorScheme.brightness == Brightness.light;
    Color tint(double alpha) => Color.alphaBlend(
      colorScheme.primary.withValues(alpha: alpha),
      colorScheme.surface,
    );
    return [
      tint(
        light ? AppOpacity.workspaceGlowLight : AppOpacity.workspaceGlowDark,
      ),
      tint(
        light ? AppOpacity.workspaceEdgeLight : AppOpacity.workspaceEdgeDark,
      ),
    ];
  }

  /// Vertical surface gradient behind the full-screen welcome, loading and
  /// create-project views.
  static BoxDecoration screenBackground(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          colorScheme.surface,
          colorScheme.surfaceContainerHighest.withValues(
            alpha: AppOpacity.divider,
          ),
        ],
      ),
    );
  }
}
