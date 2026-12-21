import 'package:code_forge/code_forge.dart';
import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/readable_error.dart';
import 'package:fide/models/text_offsets.dart';
import 'package:fide/providers/editor_navigation.dart';
import 'package:fide/providers/provider_read.dart';
import 'package:fide/services/file_type_utils.dart';
import 'package:fide/services/reference_finder.dart';
import 'package:flutter/widgets.dart';
import 'package:logging/logging.dart';

/// Moves a code editor's caret to a line or opens the definition of the
/// name at it, scrolls the caret into view and gives the editor the
/// keyboard focus, each after the frame lays it out, while the editor
/// [_isActive] says it still shows.
class EditorNavigator {
  /// Creates the navigator of [_code], acting after a frame only while
  /// [_isActive].
  EditorNavigator(this._code, this._isActive);

  /// What the editor's text starts with while its file is still loading.
  static const String loadingPrefix = '// Loading';

  final CodeForgeController _code;

  final bool Function() _isActive;

  final Logger _logger = Logger('EditorNavigator');

  /// Puts the caret at the 1-based [lineNumber] and [column]; false when
  /// the text is still loading, empty, or has no such place.
  bool select(int lineNumber, {int column = 1}) {
    final text = _code.text;
    if (text.isEmpty || text.startsWith(loadingPrefix)) return false;
    final offset = TextOffsets.offsetOf(text, lineNumber, column: column);
    if (offset == null) return false;
    _code.selection = TextSelection.fromPosition(TextPosition(offset: offset));
    return true;
  }

  /// Opens, through [read], the definition [finder] finds of the name at
  /// the caret of [filePath]; the message telling why it can't, null once
  /// it opened or a newer lookup replaced this one, whose answer shows.
  Future<String?> openDefinition(
    ReferenceFinder finder,
    String filePath,
    ProviderRead read,
  ) async {
    if (!FileTypeUtils.isDartFile(filePath)) {
      return EditorStrings.goToDefinitionReadsDart;
    }
    try {
      final place = await finder.definition(
        filePath: filePath,
        offset: _code.selection.extentOffset,
        content: _code.text,
      );
      if (_isActive()) await openPlace(read, place);
      return null;
    } catch (error) {
      final message = ReadableError.describe(error);
      return message == ReferenceFinder.superseded ? null : message;
    }
  }

  /// Scrolls the editor so the selection's start shows.
  void revealSelection() {
    try {
      final selectionStart = _code.selection.baseOffset;
      if (selectionStart < 0) return;
      _code.scrollToLine(_code.getLineAtOffset(selectionStart));
    } catch (e) {
      _logger.severe('Scrolling error: $e');
    }
  }

  /// Requests keyboard focus for the mounted code editor.
  ///
  /// CodeForge never removes its focus listener on dispose, so each mount
  /// must own its focus node; it is reached through the controller instead.
  void focus() => _code.focusNode?.requestFocus();

  /// Scrolls the selection into view once laid out, such as a search
  /// match, focus staying where it is, in the find bar.
  void revealSelectionAfterFrame() => _afterFrame(revealSelection);

  /// Focuses the editor once laid out, such as after a match is selected
  /// from a shortcut or the find bar's arrows.
  void focusAfterFrame() => _afterFrame(focus);

  /// Scrolls the selection into view and focuses the editor once laid
  /// out, as going to a line does.
  void revealAndFocusAfterFrame() => _afterFrame(() {
    revealSelection();
    focus();
  });

  /// Runs [action] after this frame, if the editor still shows.
  void _afterFrame(VoidCallback action) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_isActive()) action();
    });
  }
}
