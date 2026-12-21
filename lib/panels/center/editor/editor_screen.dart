import 'package:code_forge/code_forge.dart';
import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/document_state.dart';
import 'package:fide/models/editor_search.dart';
import 'package:fide/panels/center/editor/editor_code_pane.dart';
import 'package:fide/panels/center/editor/editor_controllers.dart';
import 'package:fide/panels/center/editor/editor_file_view.dart';
import 'package:fide/panels/center/editor/editor_screen_header.dart';
import 'package:fide/panels/center/editor/editor_session.dart';
import 'package:fide/providers/active_editor.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/markdown_preview_notifier.dart';
import 'package:fide/providers/reference_finder_provider.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/providers/ui_state_providers.dart';
import 'package:fide/services/dart_language_server.dart';
import 'package:fide/services/editor_commands.dart';
import 'package:fide/services/file_type_utils.dart';
import 'package:fide/widgets/message_box.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

/// Full-featured code editor widget with syntax highlighting, search, diff view, and file-save support.
///
/// Shows the open document of [filePath]: it loads the document's text
/// and caret when the file changes, and watches only the document's
/// fields it renders, so edits don't rebuild it through the open
/// documents.
///
/// With the project's Dart language server, it completes the code, shows
/// the documentation of what the pointer rests on and the parameters of
/// the call typed, and underlines the problems of the code as typed.
class EditorScreen extends ConsumerStatefulWidget {
  /// Creates the editor of the open [filePath], using [languageServer]
  /// when there is one.
  const EditorScreen({
    super.key,
    required this.filePath,
    this.languageServer,
    this.onClose,
  });

  /// The open file to show.
  final String filePath;

  /// The project's Dart language server, which the editor uses for as
  /// long as it lives; none when null.
  final DartLanguageServer? languageServer;

  /// Closes the editor's file, from its header's Close or a command.
  final VoidCallback? onClose;

  @override
  ConsumerState<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends ConsumerState<EditorScreen>
    implements EditorCommands {
  late final ActiveEditor _activeEditor;

  /// The editor's session and its collaborators.
  late final EditorControllers _controllers = EditorControllers(
    documents: ref.read(openDocumentsProvider.notifier),
    formatter: ref.read(codeFormatterProvider),
    git: ref.read(gitDiffsProvider),
    languageServer: widget.languageServer,
    isActive: _isActive,
  );

  bool _isDisposed = false;

  /// The session's dirty flag as last shown; the session's changes rebuild
  /// the editor only when it changes, a caret move rebuilding just the
  /// status bar.
  bool _isDirtyShown = false;

  bool _isLoading = false;

  /// The digits of the last line number, as the gutter was last sized.
  int _lineNumberDigits = 0;

  /// Writes the unsaved edits of the view showing a media file, such as a
  /// trimmed sound; null while it has none.
  AsyncCallback? _mediaSave;

  /// Whether going to a line made this Markdown file show its text though
  /// View as Markdown is on; only until another file shows or the toggle
  /// is used, so the choice still holds for the next Markdown file.
  bool _showsLine = false;

  /// The editor's text and selection.
  CodeForgeController get _code => _session.code;

  /// The file loaded, empty while none is.
  String get _currentFile => _session.filePath;

  /// The document's text, dirty state, saves, formatting and diff.
  EditorSession get _session => _controllers.session;

  /// Whether the session shows the file's diff rather than its content.
  bool get _showDiffView => _session.showsDiff;

  @override
  void initState() {
    super.initState();

    _session.addListener(_onSessionChanged);
    _controllers.search.addListener(_onSearchChanged);
    _loadDocument();

    // The status bar follows the diagnostics by itself; the light bulb
    // through the caret, which tells its line's
    _controllers.diagnostics
      ..addListener(_publishCaret)
      ..show(_currentFile, ref.read(qualityIssueIndexProvider));
    ref.listenManual(
      qualityIssueIndexProvider,
      (_, quality) => _controllers.diagnostics.show(_currentFile, quality),
    );

    // Receive menu and shortcut commands while mounted
    _activeEditor = ref.read(activeEditorProvider)..attach(this);
  }

  @override
  void dispose() {
    // Mark as disposed to prevent further operations
    _isDisposed = true;

    _activeEditor.detach(this);

    _controllers.search.removeListener(_onSearchChanged);
    _session.removeListener(_onSessionChanged);
    // Auto-saves unsaved changes
    _controllers.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(EditorScreen oldWidget) {
    super.didUpdateWidget(oldWidget);

    // Only a different file means the editor must load new content
    if (widget.filePath != oldWidget.filePath) {
      _showsLine = false;
      _mediaSave = null;
      // Leaves the diff view, which showed the previous file's
      _loadDocument();
      _controllers.diagnostics.show(
        _currentFile,
        ref.read(qualityIssueIndexProvider),
      );
      setState(() => _isLoading = false);

      // Set selection safely after the build cycle, checking mounted status and not disposed
      if (_isActive()) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final document = _document;
          if (_isActive() && document != null) {
            _session.restoreSelection(document.selection);
          }
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // The tabs and whether the file shows as plain text, not the text or
    // caret, which change on each edit
    final tabs = ref.watch(openDocumentsProvider.select((d) => d.tabs));
    ref.watch(
      openDocumentsProvider.select(
        (d) => d.documentOf(widget.filePath)?.asPlainText,
      ),
    );
    ref.watch(markdownPreviewProvider);

    return Column(
      children: [
        EditorScreenHeader(
          filePaths: tabs.filePaths,
          activeIndex: tabs.activeIndex,
          currentFile: _currentFile,
          viewKind: _viewKind,
          isDirty: _pendingSave != null,
          showDiffView: _showDiffView,
          showMarkdown: _showsMarkdown,
          onShowMarkdown: _canShowMarkdown ? _showMarkdown : null,
          onDocumentSelected: (newIndex) {
            ref.read(openDocumentsProvider.notifier).activate(newIndex);
          },
          onToggleDiffView: () {
            _toggleDiffView();
          },
          onToggleSearch: _controllers.search.toggle,
          onSave: () {
            _saveFile();
          },
          onClose: close,
        ),

        Expanded(
          child: EditorFileView(
            session: _session,
            viewKind: _viewKind,
            isLoading: _isLoading,
            showsMarkdown: _showsMarkdown,
            codePane: _buildCodePane,
            onOpenAsPlainText: _openAsPlainText,
            onMediaSaveChanged: (save) => setState(() => _mediaSave = save),
          ),
        ),
      ],
    );
  }

  /// The open document of [EditorScreen.filePath], or null once it is
  /// closed.
  DocumentState? get _document =>
      ref.read(openDocumentsProvider).documentOf(widget.filePath);

  /// Whether the editor still shows, for the work done after a frame.
  bool _isActive() => mounted && !_isDisposed;

  /// Loads the open document of [EditorScreen.filePath] into the session.
  void _loadDocument() {
    _session.load(_document ?? DocumentState(filePath: widget.filePath));
    _isDirtyShown = _session.isDirty;
    _lineNumberDigits = '${_code.lineCount}'.length;
    // The Git panel opens a changed file on its diff, asked before it loaded
    if (ref.read(activeEditorProvider).takeDiffRequest(widget.filePath)) {
      WidgetsBinding.instance.addPostFrameCallback((_ /* timeStamp */) {
        if (mounted && !_showDiffView) _toggleDiffView();
      });
    }
  }

  /// The code with its find and status bars.
  Widget _buildCodePane(BuildContext _) => EditorCodePane(
    controllers: _controllers,
    language:
        _document?.language ?? FileTypeUtils.languageForFile(_currentFile),
    isActive: _isActive,
    onGoToDefinition: goToDefinition,
    onFindNext: findNext,
    onFindPrevious: findPrevious,
    onReplaceAll: _replaceAllMatches,
    onFormat: () {
      _formatFile();
    },
    onToggleAllRegions: () => setState(_controllers.folding.toggleAll),
  );

  /// Whether [_currentFile] is Markdown shown in the code editor, which can
  /// also show it rendered.
  bool get _canShowMarkdown =>
      _viewKind == FileViewKind.code && FileTypeUtils.isMarkdown(_currentFile);

  /// Whether [_currentFile] shows as rendered Markdown: the user chose it
  /// for Markdown files, and neither the diff view, which shows the text's
  /// changes, nor a line gone to shows instead.
  bool get _showsMarkdown =>
      !_showDiffView &&
      !_showsLine &&
      _canShowMarkdown &&
      ref.read(markdownPreviewProvider);

  /// Shows Markdown files rendered when [show], else as their text,
  /// leaving the diff view, and remembers the choice.
  void _showMarkdown(bool show) {
    if (_showDiffView) _toggleDiffView();
    setState(() => _showsLine = false);
    ref.read(markdownPreviewProvider.notifier).setPreview(show);
  }

  /// How [_currentFile] shows: as code once opened as plain text, else as
  /// its type calls for.
  FileViewKind get _viewKind => (_document?.asPlainText ?? false)
      ? FileViewKind.code
      : FileTypeUtils.viewKindOf(_currentFile);

  /// Shows [_currentFile] as plain text, or says why it can't.
  Future<void> _openAsPlainText() async {
    final opened = await ref
        .read(openDocumentsProvider.notifier)
        .openAsPlainText(_currentFile);
    if (!opened && mounted) {
      MessageBox.showError(
        context,
        EditorStrings.currentFileIsNotATextFile(p.basename(_currentFile)),
      );
    }
  }

  @override
  void close() => widget.onClose?.call();

  @override
  void findNext() {
    if (_controllers.search.findNext()) {
      _controllers.navigator.focusAfterFrame();
    }
  }

  @override
  void findPrevious() {
    if (_controllers.search.findPrevious()) {
      _controllers.navigator.focusAfterFrame();
    }
  }

  @override
  Future<void> goToDefinition() async {
    final finder = ref.read(referenceFinderProvider);
    if (finder == null || _showDiffView || _viewKind != FileViewKind.code) {
      return;
    }
    final refusal = await _controllers.navigator.openDefinition(
      finder,
      _currentFile,
      ref.read,
    );
    if (refusal != null && mounted) MessageBox.showInfo(context, refusal);
  }

  @override
  void navigateToLine(int lineNumber, {int column = 1}) {
    // Don't navigate while the file is loading or none is loaded
    if (_isLoading || _currentFile.isEmpty) return;
    // The line shows in the text, not in the rendered Markdown
    final showsMarkdown = _showsMarkdown;
    if (!_controllers.navigator.select(lineNumber, column: column)) return;
    if (showsMarkdown) _showsLine = true;
    // Rebuilds so the selection shows
    if (mounted) setState(() {});
    _controllers.navigator.revealAndFocusAfterFrame();
  }

  @override
  void openSearch() => _controllers.search.open();

  @override
  void showActions() {
    if (_viewKind == FileViewKind.code && !_showDiffView) {
      _controllers.actionsRequests.value++;
    }
  }

  @override
  Future<void> save() => _saveFile();

  @override
  Future<void> formatFile() async {
    // As the status bar's Format File: not while the diff shows
    if (_viewKind == FileViewKind.code &&
        !_showDiffView &&
        _session.canFormat) {
      await _formatFile();
    }
  }

  @override
  String get searchSeed => _controllers.search.seed;

  @override
  bool showDiffOf(String filePath) {
    if (filePath != widget.filePath) return false;
    if (!_showDiffView) _toggleDiffView();
    return true;
  }

  /// Formats the editor's text, unsaved edits included, without saving it.
  Future<void> _formatFile() async {
    if (_currentFile.isEmpty) return;

    // Only a formatter run shows the loading view, not a refusal
    final formatting = _session.canFormat;
    try {
      if (formatting) setState(() => _isLoading = true);

      final (:formatted, :outcome) = await _session.formatText();
      if (!mounted) return;
      if (formatted == null) {
        MessageBox.showOutcome(context, outcome);
        return;
      }
      // Use addPostFrameCallback to ensure we're not in the middle of a build/layout
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          // An edit like any other: the change listener marks the buffer
          // dirty (unless formatting changed nothing) and publishes it
          _code.text = formatted;
          MessageBox.showOutcome(context, outcome);
        }
      });
    } finally {
      if (formatting && mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  /// Rebuilds for the find bar's visibility, query and matches.
  void _onSearchChanged() {
    if (_isActive()) setState(() {});
  }

  /// Rebuilds when the session's dirty flag changes (the status bar
  /// follows the caret by itself) and publishes the cursor line.
  void _onSessionChanged() {
    if (!_isActive()) return;

    final isDirty = _session.isDirty;
    // The gutter widens as the line numbers gain a digit
    final digits = '${_code.lineCount}'.length;
    if (isDirty != _isDirtyShown || digits != _lineNumberDigits) {
      setState(() {
        _isDirtyShown = isDirty;
        _lineNumberDigits = digits;
      });
    }

    // Notify cursor position changes
    ref.read(editorCursorLineProvider.notifier).set(_session.cursor.line);
    _publishCaret();
  }

  /// Tells the light bulb what the caret is on, and its line's findings.
  void _publishCaret() {
    if (_viewKind != FileViewKind.code) return;
    final caret = _session.caret(
      finding: _controllers.diagnostics.onLine(_session.cursor.line - 1),
    );
    if (caret != null) _controllers.caret.value = caret;
  }

  /// Replaces every search match in one undoable edit and confirms how
  /// many.
  void _replaceAllMatches() {
    final count = _controllers.search.replaceAll();
    if (count == 0) return;
    MessageBox.showSuccess(context, EditorSearch.replacedMessage(count));
  }

  /// What Save writes: the code's edits, or the media view's; null without
  /// changes to save, so Save never writes a file it didn't change, such
  /// as an image, whose document holds no text.
  AsyncCallback? get _pendingSave => _viewKind == FileViewKind.code
      ? (_isDirtyShown ? _session.save : null)
      : _mediaSave;

  /// Writes the file's unsaved changes and confirms it; does nothing
  /// without changes.
  Future<void> _saveFile() async {
    final save = _pendingSave;
    if (save == null) return;
    final outcome = await _session.saveReporting(save);
    if (mounted) MessageBox.showOutcome(context, outcome);
  }

  /// Shows the file's side-by-side git diff, or leaves it, saying why it
  /// can't show.
  Future<void> _toggleDiffView() async {
    final refusal = await _session.toggleDiff();
    if (!mounted) return;
    if (refusal == null) {
      setState(() {});
    } else {
      MessageBox.showOutcome(context, refusal);
    }
  }
}
