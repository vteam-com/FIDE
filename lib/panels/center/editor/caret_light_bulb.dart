import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/editor_caret.dart';
import 'package:fide/models/quality_issue.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/panels/center/editor/code_forge_renderer.dart';
import 'package:fide/panels/center/editor/editor_metrics.dart';
import 'package:fide/providers/project_overview_providers.dart';
import 'package:fide/theme/app_theme.dart';
import 'package:fide/widget_services/caret_action.dart';
import 'package:fide/widgets/compact_icon_button.dart';
import 'package:fide/widgets/icon_menu_item.dart';
import 'package:fide/widgets/status_tone_style.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// A light bulb before the code of the editor [child]'s caret line, in
/// the strip between the gutter and the code ([EditorMetrics]),
/// where the eyes already are, opening the menu of what to do with the
/// name at the [caret] and its file ([CaretAction.menuItems]). It takes
/// the tone of the most serious quality issue found on the caret's line,
/// orange for a warning, whose fixes then lead its menu.
///
/// It follows the caret through [CodeForgeRenderer.caretOf], and hides
/// while the code scrolls, until the caret moves again.
class CaretLightBulb extends ConsumerStatefulWidget {
  /// Creates the bulb of [child], on [caret].
  const CaretLightBulb({
    super.key,
    required this.caret,
    required this.menuRequests,
    required this.left,
    required this.child,
  });

  /// Where the bulb's strip starts: the gutter's width.
  final double left;

  /// What the caret is on; null while the editor shows no code.
  final ValueListenable<EditorCaret?> caret;

  /// The code editor, a `CodeForge`.
  final Widget child;

  /// Notifies each time the menu is asked for from the keyboard
  /// (`AppShortcut.showActions`).
  final Listenable menuRequests;

  @override
  ConsumerState<CaretLightBulb> createState() => _CaretLightBulbState();
}

class _CaretLightBulbState extends ConsumerState<CaretLightBulb> {
  /// The bulb's button, under which the menu opens.
  final GlobalKey _bulbKey = GlobalKey();

  /// The renderer's caret position, followed once found.
  ValueNotifier<Offset>? _caretTop;

  /// Whether the code scrolled since the caret last moved, leaving the
  /// bulb where the line was.
  bool _hasScrolled = false;

  @override
  void initState() {
    super.initState();
    widget.caret.addListener(_onCaretMoved);
    widget.menuRequests.addListener(_onMenuRequested);
    _followAfterFrame();
  }

  @override
  void didUpdateWidget(CaretLightBulb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.caret, widget.caret)) {
      oldWidget.caret.removeListener(_onCaretMoved);
      widget.caret.addListener(_onCaretMoved);
    }
    if (!identical(oldWidget.menuRequests, widget.menuRequests)) {
      oldWidget.menuRequests.removeListener(_onMenuRequested);
      widget.menuRequests.addListener(_onMenuRequested);
    }
    // A new editor (another theme) brings a new renderer
    _followAfterFrame();
  }

  @override
  void dispose() {
    widget.caret.removeListener(_onCaretMoved);
    widget.menuRequests.removeListener(_onMenuRequested);
    _caretTop?.removeListener(_onCaretMoved);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final caret = widget.caret.value;
    final top = _caretTop?.value;
    // Rebuilt as the issues change, the bulb toning with them
    final quality = ref.watch(qualityIssueIndexProvider);
    // A file always has a menu, as revealing it in the file manager always
    // applies: its entries are built once it opens
    final isShown = caret != null && top != null && !_hasScrolled;
    return NotificationListener<ScrollUpdateNotification>(
      onNotification: (_) {
        if (!_hasScrolled) setState(() => _hasScrolled = true);
        return false;
      },
      child: Stack(
        children: [
          widget.child,
          if (isShown)
            Positioned(
              left: widget.left,
              top: EditorMetrics.bulbTop(top.dy),
              child: CompactIconButton(
                key: _bulbKey,
                icon: AppIcon.lightBulb,
                tooltip: AppStrings.showActions,
                color: _colorOf(quality.issuesAt(caret.filePath, caret.line)),
                onPressed: _showMenu,
              ),
            ),
        ],
      ),
    );
  }

  /// The bulb's color over [issues], those on the caret's line: the
  /// readable color of their most serious tone, a warning's or an
  /// error's, else the primary color.
  Color _colorOf(List<QualityIssue> issues) {
    final colorScheme = Theme.of(context).colorScheme;
    final tones = {for (final issue in issues) issue.tone};
    final tone = tones.contains(StatusTone.error)
        ? StatusTone.error
        : tones.contains(StatusTone.warning)
        ? StatusTone.warning
        : null;
    return tone == null
        ? colorScheme.primary
        : AppTheme.readable(tone.color, colorScheme);
  }

  /// Shows the bulb again where the caret now is.
  void _onCaretMoved() {
    if (mounted) setState(() => _hasScrolled = false);
  }

  /// Follows the renderer's caret once [CaretLightBulb.child] is laid out.
  void _followAfterFrame() {
    WidgetsBinding.instance.addPostFrameCallback((_ /* timeStamp */) {
      if (!mounted) return;
      final caretTop = CodeForgeRenderer.caretOf(context);
      if (caretTop == null || identical(caretTop, _caretTop)) return;
      _caretTop?.removeListener(_onCaretMoved);
      setState(() => _caretTop = caretTop..addListener(_onCaretMoved));
    });
  }

  /// Opens the menu, showing the bulb first when scrolling hid it.
  void _onMenuRequested() {
    if (!mounted) return;
    setState(() => _hasScrolled = false);
    WidgetsBinding.instance.addPostFrameCallback((_ /* timeStamp */) {
      if (mounted) _showMenu();
    });
  }

  /// Opens the menu of what to do at the caret under the bulb; nothing
  /// while no bulb shows.
  void _showMenu() {
    final caret = widget.caret.value;
    final box = _bulbKey.currentContext?.findRenderObject() as RenderBox?;
    if (caret == null || box == null) return;
    showActionMenu(
      context,
      box.localToGlobal(box.size.bottomLeft(Offset.zero)),
      CaretAction.menuItems(context, ref, caret),
    );
  }
}
