import 'dart:async';

import 'package:code_forge/code_forge.dart';
import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/action_outcome.dart';
import 'package:fide/models/document_state.dart';
import 'package:fide/models/editor_caret.dart';
import 'package:fide/models/editor_diff_outcome.dart';
import 'package:fide/models/line_column.dart';
import 'package:fide/models/readable_error.dart';
import 'package:fide/models/text_edit.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/services/code_formatter.dart';
import 'package:fide/services/dart_language_server.dart';
import 'package:fide/services/file_type_utils.dart';
import 'package:fide/services/git_diffs.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:logging/logging.dart';
import 'package:path/path.dart' as p;

/// The text of one editor and what happens to it: the document loaded in
/// its [code] controller, whether it is dirty against [savedText], and
/// its saves, formatting and git diff. Every edit is published to the
/// open documents; a caret move is not, as it changes no text: the caret
/// is published when the session leaves the file (see [load] and
/// [dispose]). Listeners are told of each change.
///
/// With a Dart language server, each Dart file of the project loaded is
/// shown to it, which then completes and checks the text as typed.
class EditorSession extends ChangeNotifier {
  /// Creates a session publishing to the open documents, formatting with
  /// the code formatter, diffing against HEAD with the git service, and
  /// showing its Dart files to [languageServer] when there is one.
  EditorSession({
    required this._documents,
    required this._formatter,
    required this._git,
    DartLanguageServer? languageServer,
  }) : _languageServer = languageServer,
       code = CodeForgeController(lspConfig: languageServer?.config) {
    // Opening a file, CodeForge would show the server the file as saved,
    // read from disk, unless it is served from a URL
    if (languageServer != null) code.fileUrl = _servedFromEditor;
    code
      ..setUndoController(undo)
      ..addListener(_onCodeChanged);
  }

  /// The [CodeForgeController.fileUrl] telling CodeForge that the text is
  /// the editor's own, so it shows the language server the file loaded,
  /// unsaved edits included.
  static const String _servedFromEditor = 'fide-editor:';

  /// The editor's text and selection.
  final CodeForgeController code;

  /// The edits of [code] to undo and redo, kept while the diff view stands
  /// in for the editor, so a change it discards can be undone, and cleared
  /// when another file loads, whose offsets they aren't.
  final UndoRedoController undo = UndoRedoController();

  final OpenDocumentsNotifier _documents;

  final DartLanguageServer? _languageServer;

  final CodeFormatter _formatter;

  final GitDiffs _git;

  final Logger _logger = Logger('EditorSession');

  /// The caret's line and column since the last change; null until
  /// [cursor] computes them.
  LineColumn? _cursor;

  ({String oldText, String newText})? _diff;

  String _filePath = '';

  bool _isDirty = false;

  bool _isDisposed = false;

  /// Whether [_quietly] is changing [code], whose changes then publish
  /// nothing.
  bool _isQuiet = false;

  /// Whether the file loaded is a placeholder for text that couldn't be
  /// read, kept read-only.
  bool _isUnreadable = false;

  bool _showsDiff = false;

  /// The [CodeForgeController.contentVersion] last loaded or published,
  /// telling an edit from a change that leaves the text as it is.
  int _publishedVersion = 0;

  /// The selection the open documents record for [filePath].
  TextSelection _publishedSelection = const TextSelection.collapsed(offset: 0);

  String _savedText = '';

  /// Whether the file loaded shows a placeholder for text that couldn't
  /// be read, never edited.
  bool get isUnreadable => _isUnreadable;

  /// Whether the file's type can be formatted, its text read.
  bool get canFormat => !_isUnreadable && CodeFormatter.canFormat(_filePath);

  /// What the caret is on, with [finding], its line's problems; null
  /// without a file, a valid selection, or the file's own text.
  EditorCaret? caret({ActionOutcome? finding}) {
    final selection = code.selection;
    // A placeholder's offsets are not the file's
    if (_filePath.isEmpty || _isUnreadable || !selection.isValid) {
      return null;
    }
    final LineColumn(:line, :column) = cursor;
    final lineIndex = line - 1;
    final first = _cursorAt(selection.start).line;
    final end = _cursorAt(selection.end);
    return EditorCaret.at(
      filePath: _filePath,
      line: line,
      lineText: code.getLineText(lineIndex),
      lineOffset: code.getLineStartOffset(lineIndex),
      caretColumn: column,
      selectionStart: selection.start,
      selected: selection.isCollapsed ? '' : selection.textInside(code.text),
      firstLine: first,
      // Whole lines selected end at the start of the next one
      lastLine: end.column == 1 && end.line > first ? end.line - 1 : end.line,
      finding: finding,
    );
  }

  /// Line and column of the caret in the text, 1-based; computed once
  /// per change from the controller's line index.
  LineColumn get cursor => _cursor ??= _cursorAt(code.selection.base.offset);

  /// The sides of the diff view once [loadDiff] loaded them: the
  /// committed text and the editor's; null until then and after
  /// [clearDiff].
  ({String oldText, String newText})? get diff => _diff;

  /// The file loaded, empty while none is.
  String get filePath => _filePath;

  /// Whether the text differs from [savedText].
  bool get isDirty => _isDirty;

  /// The text as last loaded or saved.
  String get savedText => _savedText;

  /// Whether the editor shows the file's diff view rather than its
  /// content, as [toggleDiff] last left it; never right after [load].
  bool get showsDiff => _showsDiff;

  /// Shows the diff view, as [openDiff] loads it, or leaves it, forgetting
  /// the [diff]; the outcome telling why the view can't show, null once
  /// it toggled.
  Future<ActionOutcome?> toggleDiff() async {
    if (_showsDiff) {
      _showsDiff = false;
      clearDiff();
      return null;
    }
    final refusal = await openDiff();
    if (refusal == null && !_isDisposed) {
      _showsDiff = true;
      notifyListeners();
    }
    return refusal;
  }

  /// Puts back a change of the [diff] as committed: applies [edit], made
  /// on the diff's modified text, to the editor's text as one edit to
  /// undo, then shows the diff of the text it leaves. An edit made on a
  /// text the editor no longer holds is dropped.
  void discardChange(TextEdit edit) {
    final diff = _diff;
    if (diff == null || diff.newText != code.text) return;
    applyEdit(edit);
    _diff = (oldText: diff.oldText, newText: code.text);
    notifyListeners();
  }

  /// Applies [edit], made on the editor's text, as one edit to undo.
  void applyEdit(TextEdit edit) {
    // Never merged with the typing before it, so undone alone
    final step = undo.beginCompoundOperation();
    code.replaceRange(edit.offset, edit.end, edit.replacement);
    step.end();
  }

  /// Forgets the loaded [diff].
  void clearDiff() {
    _diff = null;
    notifyListeners();
  }

  /// Formats the text, unsaved edits included, and returns the result
  /// without applying or saving it; throws when the formatter fails.
  Future<String> format() => _formatter.format(_filePath, code.text);

  /// Formats the text as [format] does, without applying it: the
  /// [formatted] text for the editor to apply, then to tell [outcome];
  /// without [formatted], [outcome] tells why there is none: the file's
  /// type can't be formatted, its text couldn't be read, or the formatter
  /// failed.
  Future<({String? formatted, ActionOutcome outcome})> formatText() async {
    if (_isUnreadable) {
      return (
        formatted: null,
        outcome: const ActionOutcome.info(EditorStrings.unreadableNotEdited),
      );
    }
    if (!canFormat) {
      return (
        formatted: null,
        outcome: ActionOutcome.info(
          EditorStrings.formattingOnlySupportedFor(
            CodeFormatter.supportedDescription,
          ),
        ),
      );
    }
    try {
      return (
        formatted: await format(),
        outcome: const ActionOutcome.success(
          EditorStrings.fileFormattedSuccessfully,
        ),
      );
    } catch (e) {
      return (
        formatted: null,
        outcome: ActionOutcome.failure(
          ReadableError.failed(EditorStrings.formatTheFile, e),
        ),
      );
    }
  }

  /// Loads what the diff view shows, as [loadDiff] does: null when the
  /// view can show, the outcome telling why not otherwise (no file, not a
  /// Git repository, no change, or the error getting the diff). An image
  /// needs no [diff], as its diff view reads both versions itself.
  Future<ActionOutcome?> openDiff() async {
    if (_filePath.isEmpty) {
      return const ActionOutcome.failure(EditorStrings.noFileSelected);
    }
    if (FileTypeUtils.isImageFile(_filePath)) return null;
    try {
      return switch (await loadDiff()) {
        EditorDiffOutcome.notGitRepository => const ActionOutcome.failure(
          EditorStrings.notAGitRepository,
        ),
        EditorDiffOutcome.unchanged => const ActionOutcome.info(
          EditorStrings.noChangesToShow,
        ),
        EditorDiffOutcome.loaded => null,
      };
    } catch (e) {
      return ActionOutcome.failure(
        ReadableError.failed(EditorStrings.getTheDiff, e),
      );
    }
  }

  /// Runs [save], the code's [save] or a media view's, writing the file
  /// loaded, and tells how it went, naming the file.
  Future<ActionOutcome> saveReporting(AsyncCallback save) async {
    final name = p.basename(_filePath);
    if (_isUnreadable) {
      return const ActionOutcome.info(EditorStrings.unreadableNotSaved);
    }
    try {
      await save();
      return ActionOutcome.success(EditorStrings.savedName(name));
    } catch (error) {
      return ActionOutcome.failure(
        ReadableError.failed(EditorStrings.saveName(name), error),
      );
    }
  }

  /// Loads the committed text of the file against the editor's into
  /// [diff], saying whether there is one to show.
  Future<EditorDiffOutcome> loadDiff() async {
    final diff = await _git.diffAgainstHead(_filePath, newText: code.text);
    if (diff == null) return EditorDiffOutcome.notGitRepository;
    if (diff.oldText == diff.newText) return EditorDiffOutcome.unchanged;
    _diff = diff;
    notifyListeners();
    return EditorDiffOutcome.loaded;
  }

  /// Loads [document] into the editor, replacing the text, selection and
  /// dirty state without publishing them back as an edit; listeners are
  /// not told, as the loader shows the document itself. The caret left in
  /// the file shown before is published for it.
  void load(DocumentState document) {
    _publishSelection();
    // The diff shown was the previous file's; showing it again loads
    // this file's
    _showsDiff = false;
    _filePath = document.filePath;
    // A placeholder for text that couldn't be read is never edited; set
    // before the text, whose change tells CodeForge to read it
    // Changed only with it, as CodeForge's inlay hints set it too
    final wasUnreadable = _isUnreadable;
    _isUnreadable = document.isUnreadable;
    if (_isUnreadable || wasUnreadable) code.readOnly = _isUnreadable;
    _quietly(() => code.text = document.content);
    undo.clear();
    _showToLanguageServer();
    restoreSelection(document.selection);
    _publishedVersion = code.contentVersion;
    _publishedSelection = document.selection;
    _isDirty = document.isDirty;
    _savedText = document.content;
  }

  /// Moves the caret to [selection] without publishing it as an edit;
  /// clamped to the text, as a caret published for an earlier text of the
  /// file may lie past its end.
  void restoreSelection(TextSelection selection) {
    final length = code.length;
    _quietly(
      () => code.selection = selection.copyWith(
        baseOffset: selection.baseOffset.clamp(0, length),
        extentOffset: selection.extentOffset.clamp(0, length),
      ),
    );
  }

  /// Writes the text to the file and records it as saved; throws when the
  /// write fails. A file whose text couldn't be read is left as it is.
  Future<void> save() async {
    if (_filePath.isEmpty || _isUnreadable) return;
    final text = code.text;
    await _documents.save(_filePath, text);
    if (_isDisposed) return;
    _savedText = text;
    _isDirty = text != code.text;
    notifyListeners();
  }

  /// Writes unsaved edits to disk at once, as the closing editor can
  /// neither wait nor report, publishes the caret, stops showing the file
  /// to the language server, then releases the controller.
  @override
  void dispose() {
    _isDisposed = true;
    code.removeListener(_onCodeChanged);
    _publishSelection();
    if (_isDirty && _filePath.isNotEmpty && !_isUnreadable) {
      try {
        _documents.saveOnClose(_filePath, code.text);
      } catch (e) {
        _logger.warning('Error auto-saving file on close: $e');
      }
    }
    if (code.openedFile case final shown?) {
      _languageServer?.close(shown, editor: code);
    }
    code.dispose();
    undo.dispose();
    super.dispose();
  }

  /// The 1-based line and column of [offset], clamped to the text, from
  /// the controller's line index instead of a scan of the text.
  LineColumn _cursorAt(int offset) {
    final clamped = offset.clamp(0, code.length);
    final line = code.getLineAtOffset(clamped);
    return LineColumn(line + 1, clamped - code.getLineStartOffset(line) + 1);
  }

  /// On an edit, marks the text dirty when it differs from [savedText] and
  /// publishes the text and the selection; a caret move or a decoration
  /// publishes nothing. Listeners are told of either.
  void _onCodeChanged() {
    if (_isDisposed || _isQuiet) return;
    _cursor = null;
    if (_isUnreadable) {
      // CodeForge's inlay hint gesture clears readOnly when it ends: set
      // again before CodeForge's listener, added after this one, reads it;
      // an edit made meanwhile undone, publishing nothing
      code.readOnly = true;
      if (code.contentVersion != _publishedVersion) {
        _quietly(() => code.text = _savedText);
        _publishedVersion = code.contentVersion;
      }
      notifyListeners();
      return;
    }
    final version = code.contentVersion;
    if (version != _publishedVersion) {
      _publishedVersion = version;
      final text = code.text;
      _isDirty = text != _savedText;
      _publishedSelection = code.selection;
      _documents.update(
        _filePath,
        content: text,
        selection: _publishedSelection,
        isDirty: _isDirty,
      );
    }
    notifyListeners();
  }

  /// Records the caret in the open documents when it moved since last
  /// published. Deferred to a microtask, as the session leaves a file
  /// while widgets build, when providers can't change.
  void _publishSelection() {
    final selection = code.selection;
    if (_filePath.isEmpty || selection == _publishedSelection) return;
    final filePath = _filePath;
    final documents = _documents;
    _publishedSelection = selection;
    scheduleMicrotask(() {
      if (documents.mounted) documents.update(filePath, selection: selection);
    });
  }

  /// Shows [filePath] to the language server when it analyzes the file,
  /// with the text just loaded. The file shown before stops being shown,
  /// else the server would keep analyzing it as the editor left it rather
  /// than as saved, even once changed on disk.
  void _showToLanguageServer() {
    final server = _languageServer;
    if (server == null) return;
    final shown = code.openedFile;
    // A placeholder is never shown: the server goes on with what is on disk
    if (!_isUnreadable && server.analyzes(_filePath)) {
      // CodeForge stops showing the file shown before itself; the text
      // just loaded goes to the server with the file, edits made while it
      // opens it following once open
      if (shown != _filePath) {
        code.openFile = _filePath;
        unawaited(server.resyncOnceOpen(code));
      }
    } else if (shown != null) {
      code.openFile = null;
      server.close(shown, editor: code);
    }
  }

  /// Runs [change] on [code] without publishing it as an edit; the caret
  /// may move, so its [cursor] is computed again. The listener stays
  /// registered, first, ahead of CodeForge's own (see [_onCodeChanged]).
  void _quietly(VoidCallback change) {
    _isQuiet = true;
    try {
      change();
    } finally {
      _isQuiet = false;
    }
    _cursor = null;
  }
}
