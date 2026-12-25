import 'package:fide/constants/constants.dart';
import 'package:fide/models/architecture_focus.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/panels/center/architecture/architecture_role_style.dart';
import 'package:fide/widgets/clickable.dart';
import 'package:fide/widgets/file_icon_utils.dart';
import 'package:fide/widgets/outlined_surface.dart';
import 'package:fide/widgets/status_indicator.dart';
import 'package:fide/widgets/surface_padding.dart';
import 'package:fide/widgets/tree_row.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

/// One file of the architecture graph: its [TreeRow], as the file lists
/// show it, in an [OutlinedSurface] outlined in its [role]'s color, flagged
/// when fCheck reports [issues] about it.
/// Pressing it selects it at once, pressing it again quickly opens it
/// ([Clickable]), and hovering it focuses it.
class ArchitectureNode extends StatelessWidget {
  /// Creates the box of the file at [path].
  const ArchitectureNode({
    super.key,
    required this.path,
    required this.rootPath,
    required this.role,
    this.isSelected = false,
    this.isMatch = false,
    this.issues = const [],
    this.onHover,
    this.onSelect,
    this.onOpen,
  });

  /// Alpha of the surface-colored veil over a dimmed box: what lets the
  /// box show through at [AppOpacity.faint], as the panel's surface
  /// shows through a box faded to it, without a layer per box.
  static const double _dimmedVeilAlpha = 1 - AppOpacity.faint;

  /// Whether the file matches the filter, outlined to stand out.
  final bool isMatch;

  /// Whether the file is the selected one, filled and in bold.
  final bool isSelected;

  /// fCheck's layering findings about the file.
  final List<String> issues;

  /// Called with true when the pointer enters the box, false when it
  /// leaves.
  final ValueChanged<bool>? onHover;

  /// Opens the file in the editor.
  final VoidCallback? onOpen;

  /// Selects the file.
  final VoidCallback? onSelect;

  /// Absolute path of the file.
  final String path;

  /// How the file relates to the focused one.
  final ArchitectureRole role;

  /// The project folder; the tooltip shows [path] relative to it.
  final String rootPath;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isPlain =
        role == ArchitectureRole.plain || role == ArchitectureRole.dimmed;
    final highlight = !isPlain
        ? role.color(theme)
        : isMatch && role == ArchitectureRole.plain
        ? ArchitectureRole.focused.color(theme)
        : null;
    return MouseRegion(
      onEnter: (_) => onHover?.call(true),
      onExit: (_) => onHover?.call(false),
      // Dimmed under a veil of the panel's surface color: the look of a
      // faded box, drawn in one rectangle rather than an opacity layer
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          color: role == ArchitectureRole.dimmed
              ? theme.colorScheme.surface.withValues(alpha: _dimmedVeilAlpha)
              : null,
          borderRadius: AppRadius.box,
        ),
        child: OutlinedSurface(
          padding: SurfacePadding.none,
          highlight: highlight,
          child: Clickable(
            onTap: onSelect,
            onDoubleTap: onOpen,
            child: TreeRow(
              icon: FileIconUtils.ofPath(path),
              name: p.basename(path),
              path: path,
              rootPath: rootPath,
              note: issues.isEmpty ? null : issues.join('\n\n'),
              highlighted: isSelected || role == ArchitectureRole.focused,
              trailing: [
                if (issues.isNotEmpty) StatusIndicator.tone(StatusTone.warning),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
