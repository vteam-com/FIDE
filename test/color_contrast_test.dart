import 'package:fide/constants/constants.dart';
import 'package:fide/models/font_sample_colors.dart';
import 'package:fide/models/git_file_status.dart';
import 'package:fide/models/image_backdrop.dart';
import 'package:fide/models/outline_kind.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/panels/center/editor/editor_popup_style.dart';
import 'package:fide/theme/app_theme.dart';
import 'package:fide/widgets/git_file_status_style.dart';
import 'package:fide/widgets/outline_kind_style.dart';
import 'package:fide/widgets/status_tone_style.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Points sampled along the workspace gradient, from its glow to its edge.
const int _gradientSamples = 10;

/// Every text and glyph color the app draws reads on what it is drawn on,
/// at WCAG 2 level AA, in both themes.
void main() {
  /// Expects [foreground] to reach [minimum] contrast on [background].
  void expectContrast(
    Color foreground,
    Color background,
    double minimum,
    String what,
  ) {
    expect(
      AppTheme.contrast(foreground, background),
      greaterThanOrEqualTo(minimum),
      reason: what,
    );
  }

  for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
    final colorScheme = theme.colorScheme;
    final brightness = colorScheme.brightness.name;
    final surfaces = {
      'surface': colorScheme.surface,
      'surfaceContainerLowest': colorScheme.surfaceContainerLowest,
      'surfaceContainerLow': colorScheme.surfaceContainerLow,
      'surfaceContainer': colorScheme.surfaceContainer,
      'surfaceContainerHigh': colorScheme.surfaceContainerHigh,
      'surfaceContainerHighest': colorScheme.surfaceContainerHighest,
    };

    test('status colors read as text on every $brightness surface', () {
      for (final tone in StatusTone.values) {
        for (final MapEntry(key: name, value: surface) in surfaces.entries) {
          expectContrast(
            tone.readableIn(colorScheme),
            surface,
            AppTheme.minTextContrast,
            '${tone.name} on $name',
          );
        }
      }
    });

    test('the bars of the frame chart read on the $brightness fill of the '
        'frame picked', () {
      for (final tone in [StatusTone.success, StatusTone.warning]) {
        expectContrast(
          tone.readableIn(colorScheme),
          colorScheme.secondaryContainer,
          AppTheme.minGlyphContrast,
          '${tone.name} bar on the frame picked',
        );
      }
    });

    test('Git status tags read on every $brightness surface', () {
      for (final status in GitFileStatus.values) {
        if (status.symbol.isEmpty) continue;
        for (final MapEntry(key: name, value: surface) in surfaces.entries) {
          expectContrast(
            AppTheme.readable(status.color(colorScheme), colorScheme),
            surface,
            AppTheme.minTextContrast,
            'git ${status.name} tag on $name',
          );
        }
      }
    });

    test('text reads on every $brightness badge, message and button fill', () {
      final fills = {
        for (final tone in StatusTone.values) tone.name: tone.color,
        for (final status in GitFileStatus.values)
          if (status.symbol.isNotEmpty)
            'git ${status.name}': status.color(colorScheme),
        'picked choice': colorScheme.primary,
      };
      for (final MapEntry(key: name, value: fill) in fills.entries) {
        expectContrast(
          AppTheme.onFill(fill),
          fill,
          AppTheme.minTextContrast,
          name,
        );
      }
    });

    test('list rows read hovered and selected on every $brightness '
        'surface', () {
      for (final MapEntry(key: name, value: surface) in surfaces.entries) {
        for (final MapEntry(key: state, value: fill) in {
          'hovered': AppTheme.hoverFillIn(colorScheme),
          'selected': AppTheme.selectedFillIn(colorScheme),
        }.entries) {
          final row = Color.alphaBlend(fill, surface);
          for (final MapEntry(key: text, value: color) in {
            'name': colorScheme.onSurface,
            'selected name': colorScheme.primary,
            'detail': colorScheme.onSurfaceVariant,
          }.entries) {
            expectContrast(
              color,
              row,
              AppTheme.minTextContrast,
              '$text, $state row on $name',
            );
          }
        }
      }
    });

    test('diff lines read on their $brightness tints', () {
      for (final MapEntry(key: name, value: surface) in surfaces.entries) {
        for (final tone in [StatusTone.error, StatusTone.success]) {
          final line = Color.alphaBlend(
            tone.readableIn(colorScheme).withValues(alpha: AppOpacity.diffLine),
            surface,
          );
          final change = Color.alphaBlend(
            tone
                .readableIn(colorScheme)
                .withValues(alpha: AppOpacity.diffChange),
            line,
          );
          for (final MapEntry(key: text, value: color) in {
            'code': colorScheme.onSurface,
            'line number': colorScheme.onSurfaceVariant,
          }.entries) {
            expectContrast(
              color,
              line,
              AppTheme.minTextContrast,
              '$text, ${tone.name} line on $name',
            );
          }
          expectContrast(
            colorScheme.onSurface,
            change,
            AppTheme.minTextContrast,
            'code, ${tone.name} change on $name',
          );
        }
      }
    });

    test("the debugger's marks read in the $brightness editor", () {
      final surface = colorScheme.surfaceContainerHighest;
      final paused = StatusTone.warning.readableIn(colorScheme);
      for (final MapEntry(key: mark, value: color) in {
        'breakpoint': StatusTone.error.readableIn(colorScheme),
        'paused arrow and bar': paused,
      }.entries) {
        expectContrast(color, surface, AppTheme.minGlyphContrast, mark);
      }
    });

    test('every $brightness syntax color reads in the editor', () {
      final surface = colorScheme.surfaceContainerHighest;
      for (final MapEntry(key: token, value: style) in AppTheme.codeTheme(
        theme,
      ).entries) {
        final color = style.color;
        if (color == null) continue;
        expectContrast(color, surface, AppTheme.minTextContrast, token);
      }
    });

    test('the $brightness code editor popups read', () {
      final hover = EditorPopupStyle.hover(theme);
      final suggestions = EditorPopupStyle.suggestions(theme);
      final background = EditorPopupStyle.background(colorScheme);
      expect(hover.backgroundColor, background);
      expect(suggestions.backgroundColor, background);
      // A completion row fills itself when selected, as a tree row does
      final fills = {
        'popup': background,
        'selected completion': Color.alphaBlend(
          AppTheme.selectedFillIn(colorScheme),
          background,
        ),
      };
      for (final MapEntry(key: name, value: fill) in fills.entries) {
        for (final MapEntry(key: text, value: color) in {
          'hover text': hover.textStyle.color!,
          'completion name': suggestions.textStyle.color!,
          'completion detail': colorScheme.onSurfaceVariant,
        }.entries) {
          expectContrast(color, fill, AppTheme.minTextContrast, '$text, $name');
        }
        for (final kind in OutlineKind.values) {
          expectContrast(
            kind.colorIn(colorScheme),
            fill,
            AppTheme.minGlyphContrast,
            '${kind.name} completion icon, $name',
          );
        }
      }
    });

    test('a section header band reads in $brightness', () {
      final band = AppTheme.headerFill(colorScheme);
      for (final MapEntry(key: name, value: text) in {
        'onSurface': colorScheme.onSurface,
        'onSurfaceVariant': colorScheme.onSurfaceVariant,
        for (final tone in StatusTone.values)
          tone.name: tone.readableIn(colorScheme),
      }.entries) {
        expectContrast(text, band, AppTheme.minTextContrast, '$name text');
      }
      expectContrast(
        colorScheme.primary,
        band,
        AppTheme.minGlyphContrast,
        'primary icon',
      );
    });

    test('the title bar, settings and project overview read on the '
        '$brightness workspace gradient', () {
      final [glow, edge] = AppTheme.workspaceColors(colorScheme);
      for (var i = 0; i <= _gradientSamples; i++) {
        final background = Color.lerp(glow, edge, i / _gradientSamples)!;
        final at = 'at step $i of $_gradientSamples, glow to edge';
        for (final MapEntry(key: name, value: text) in {
          'onSurface': colorScheme.onSurface,
          'onSurfaceVariant': colorScheme.onSurfaceVariant,
        }.entries) {
          expectContrast(
            text,
            background,
            AppTheme.minTextContrast,
            '$name text $at',
          );
        }
        for (final MapEntry(key: name, value: glyph) in {
          'primary': colorScheme.primary,
          'warning': StatusTone.warning.readableIn(colorScheme),
          // The debug toolbar's Play, ready or not, and its Stop
          for (final tone in [
            StatusTone.success,
            StatusTone.warning,
            StatusTone.error,
          ])
            '${tone.name} glyph': tone.glyphOnWorkspace(colorScheme),
        }.entries) {
          expectContrast(
            glyph,
            background,
            AppTheme.minGlyphContrast,
            '$name icon $at',
          );
        }
      }
    });

    test('the title bar\'s Play and Stop read on their $brightness circle', () {
      // Play filled in its readiness's tone, ready or not, Stop in red
      for (final tone in [
        StatusTone.success,
        StatusTone.warning,
        StatusTone.error,
      ]) {
        final fill = tone.glyphOnWorkspace(colorScheme);
        expectContrast(
          AppTheme.onFill(fill),
          fill,
          AppTheme.minGlyphContrast,
          'the glyph on its ${tone.name} circle',
        );
      }
    });
  }

  test('every terminal color but black reads on its background', () {
    for (final MapEntry(key: name, value: color) in {
      'red': TerminalPalette.red,
      'green': TerminalPalette.green,
      'yellow': TerminalPalette.yellow,
      'blue': TerminalPalette.blue,
      'magenta': TerminalPalette.magenta,
      'cyan': TerminalPalette.cyan,
      'white': TerminalPalette.white,
      'brightBlack': TerminalPalette.brightBlack,
      'brightWhite': TerminalPalette.brightWhite,
    }.entries) {
      expectContrast(
        color,
        TerminalPalette.background,
        AppTheme.minTextContrast,
        name,
      );
    }
  });

  test("the font viewer's sizes read on its paper", () {
    for (final colors in FontSampleColors.values) {
      expectContrast(
        colors.secondary,
        colors.paper == ImageBackdrop.white ? Colors.white : Colors.black,
        AppTheme.minTextContrast,
        colors.label,
      );
    }
  });

  test('white goes on dark fills, black on light ones', () {
    expect(AppTheme.onFill(StatusTone.error.color), Colors.white);
    expect(AppTheme.onFill(StatusTone.warning.color), Colors.black);
  });
}
