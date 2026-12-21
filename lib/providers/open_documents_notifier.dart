import 'dart:io';
import 'dart:math' as math;

import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/document_state.dart';
import 'package:fide/models/file_history.dart';
import 'package:fide/models/open_documents.dart';
import 'package:fide/providers/active_editor.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/providers/settable.dart';
import 'package:fide/services/editor_commands.dart';
import 'package:fide/services/file_content_reader.dart';
import 'package:fide/services/file_type_utils.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:logging/logging.dart';

/// Reloads the files at the given absolute paths in the editor, as
/// [OpenDocumentsNotifier.reloadWritten] does.
typedef ReloadWritten = Future<void> Function(Iterable<String> paths);

/// Logs the files the editor could not read.
final Logger _logger = Logger('OpenDocuments');

/// The editor's open documents and active tab.
final openDocumentsProvider =
    NotifierProvider<OpenDocumentsNotifier, OpenDocuments>(
      OpenDocumentsNotifier.new,
    );

/// Bumped each time the editor saves a file, so views derived from file
/// contents can refresh.
final savedFilesRevisionProvider = settableProvider<int>((_) => 0);

/// The absolute paths of the files the last save wrote, set as
/// [savedFilesRevisionProvider] is bumped, so the Dart language server
/// reads them again rather than when its file watcher notices them.
final lastSavedFilesProvider = settableProvider<List<String>>((_) => const []);

/// Bumped like [savedFilesRevisionProvider], but only by saves that wrote
/// a file other than Dart source, so views derived from assets and
/// platform files (such as the app icons) don't refresh for code edits.
final savedAssetsRevisionProvider = settableProvider<int>((_) => 0);

/// The absolute path of the document showing in the editor, or null,
/// selected straight from [openDocumentsProvider]: its listeners hear of a
/// change as the documents change, never while Riverpod rebuilds derived
/// providers such as [activeDocumentProvider], so they may write other
/// providers; written during that rebuild, a provider already rebuilt in it
/// would have to rebuild again, which Riverpod refuses ("Tried to rebuild
/// … multiple times in the same frame").
final ProviderListenable<String?> activeFilePathProvider = openDocumentsProvider
    .select((documents) => documents.active?.filePath);

/// The document showing in the editor, or null.
final activeDocumentProvider = Provider<DocumentState?>(
  (ref) => ref.watch(openDocumentsProvider).active,
);

/// The only writer of the editor's open documents and active tab.
class OpenDocumentsNotifier extends Notifier<OpenDocuments> {
  /// Starts with no documents open.
  @override
  OpenDocuments build() => OpenDocuments.empty;

  /// Whether the documents are still shown: false once the app (or a
  /// test's container) disposed them.
  bool get mounted => ref.mounted;

  /// Loads the text of the documents opened and writes their saves.
  FileContentReader get _reader => ref.read(fileContentReaderProvider);

  /// The mounted editor, which saves the showing document so it knows
  /// the document is saved.
  EditorDocument get _activeEditor => ref.read(activeEditorProvider);

  /// Tells the views derived from file contents that [filePaths] were
  /// written, after each [save] and [reloadWritten].
  void _onSaved(Iterable<String> filePaths) {
    ref.read(lastSavedFilesProvider.notifier).set([...filePaths]);
    ref.read(savedFilesRevisionProvider.notifier).bump();
    if (!filePaths.every(FileTypeUtils.isDartFile)) {
      ref.read(savedAssetsRevisionProvider.notifier).bump();
    }
  }

  /// Shows the tab at [index].
  void activate(int index) => _show(state.documents, index);

  /// Shows the file shown before the showing one, reopening it if closed.
  Future<void> goBack() => _revisit(state.history.back());

  /// Shows the file [goBack] left, reopening it if closed.
  Future<void> goForward() => _revisit(state.history.forward());

  /// The path of the first open document among [paths] with unsaved
  /// edits, or null when none has: a project-wide edit writing [paths]
  /// would overwrite them.
  String? unsavedAmong(Iterable<String> paths) {
    final written = paths.toSet();
    for (final document in state.documents) {
      if (document.isDirty && written.contains(document.filePath)) {
        return document.filePath;
      }
    }
    return null;
  }

  /// Shows each document whose file [movedPath] gives a new path for at
  /// that path, in the same place, with its text among [files] when
  /// written there.
  void follow(
    String? Function(String path) movedPath,
    Map<String, String> files,
  ) {
    _show([
      for (final document in state.documents)
        if (movedPath(document.filePath) case final moved?)
          document.movedTo(
            moved,
            language: FileTypeUtils.languageForFile(moved),
            // A file too big to show keeps its placeholder
            content: document.isUnreadable ? null : files[moved],
          )
        else
          document,
    ], state.activeIndex);
  }

  /// Closes the showing tab, saving its unsaved edits first, and shows
  /// the tab after it (the one before when it was the last); hides the
  /// editor when no tab is left.
  Future<void> closeActive() async {
    final closing = state.active;
    if (closing == null) return;
    if (closing.isDirty) {
      await _activeEditor.save();
    }
    // Looked up again: the tabs may have changed while saving
    final index = state.indexOf(closing.filePath);
    if (index == OpenDocuments.noActiveDocument) return;
    final kept = [...state.documents]..removeAt(index);
    _show(
      kept,
      kept.isEmpty
          ? OpenDocuments.noActiveDocument
          : math.min(index, kept.length - 1),
    );
  }

  /// Closes every tab.
  void closeAll() {
    state = OpenDocuments.empty;
  }

  /// Closes the tabs of [filePaths] that are open, then reopens the one
  /// that was showing, so it shows the files' current content, unless it
  /// was deleted.
  Future<void> reload(Iterable<String> filePaths) async {
    final paths = filePaths.toSet();
    final activePath = state.active?.filePath;
    final kept = [
      for (final document in state.documents)
        if (!paths.contains(document.filePath)) document,
    ];
    if (kept.length == state.documents.length) return;
    _show(
      kept,
      activePath == null
          ? OpenDocuments.noActiveDocument
          : kept.indexWhere((d) => d.filePath == activePath),
    );
    if (activePath != null &&
        paths.contains(activePath) &&
        await _reader.exists(activePath)) {
      await open(activePath);
    }
  }

  /// [reload]s [filePaths] after something other than the editor wrote
  /// them, then tells the views derived from them, so they refresh.
  Future<void> reloadWritten(Iterable<String> filePaths) async {
    await reload(filePaths);
    _onSaved(filePaths);
  }

  /// Shows [filePath], loading it into a new tab unless it is already open.
  Future<void> open(String filePath) async {
    final existingIndex = state.indexOf(filePath);
    if (existingIndex != OpenDocuments.noActiveDocument) {
      activate(existingIndex);
      return;
    }

    final (:content, :isUnreadable) = await _readContent(filePath);
    final document = DocumentState(
      filePath: filePath,
      content: content,
      language: FileTypeUtils.languageForFile(filePath),
      isUnreadable: isUnreadable,
    );
    final documents = [...state.documents, document];
    _show(documents, documents.length - 1);
  }

  /// Shows the open [filePath], whose type the editor doesn't support, as
  /// plain text in the code editor; false, changing nothing, when it is
  /// not open, too big, or not UTF-8 text, so a save can't overwrite it.
  Future<bool> openAsPlainText(String filePath) async {
    final index = state.indexOf(filePath);
    if (index == OpenDocuments.noActiveDocument) return false;
    try {
      if (await _reader.tryRead(filePath) == null) return false;
    } on FileSystemException {
      return false;
    }
    _show(
      [...state.documents]..[index] = state.documents[index].toPlainText(),
      state.activeIndex,
    );
    return true;
  }

  /// Writes [content] to [filePath] and records it as the clean, saved
  /// content of its document; throws, writing nothing, for a document
  /// whose text couldn't be read.
  Future<void> save(String filePath, String content) async {
    if (_isUnreadable(filePath)) {
      throw FileSystemException(EditorStrings.unreadableNotSaved, filePath);
    }
    await _reader.write(filePath, content);
    update(filePath, content: content, isDirty: false);
    _onSaved([filePath]);
  }

  /// Writes [content] to [filePath] immediately without changing state,
  /// for an editor that is closing and can neither wait nor notify;
  /// nothing for a document whose text couldn't be read.
  void saveOnClose(String filePath, String content) {
    if (_isUnreadable(filePath)) return;
    _reader.writeSync(filePath, content);
  }

  /// Records the editor's latest [content], [selection] and [isDirty] for
  /// [filePath]; does nothing when nothing changed.
  void update(
    String filePath, {
    String? content,
    TextSelection? selection,
    bool? isDirty,
  }) {
    final index = state.indexOf(filePath);
    if (index == OpenDocuments.noActiveDocument) return;

    final current = state.documents[index];
    final updated = current.copyWith(
      content: content,
      selection: selection,
      isDirty: isDirty,
    );
    if (updated == current) return;
    _show([...state.documents]..[index] = updated, state.activeIndex);
  }

  /// Shows [documents] at [activeIndex], recording the visit of the
  /// document showing then.
  void _show(List<DocumentState> documents, int activeIndex) {
    final next = OpenDocuments(documents: documents, activeIndex: activeIndex);
    state = OpenDocuments(
      documents: documents,
      activeIndex: activeIndex,
      history: state.history.visit(next.active?.filePath),
    );
  }

  /// Moves to [history]'s current visit, then shows its file: opening it
  /// records no visit, as that file is the current one already.
  Future<void> _revisit(FileHistory history) async {
    final path = history.current;
    if (path == null || history.index == state.history.index) return;
    state = OpenDocuments(
      documents: state.documents,
      activeIndex: state.activeIndex,
      history: history,
    );
    await open(path);
  }

  /// Saves every document with unsaved edits: the showing one through
  /// the active editor, the others (and that one without an editor) from
  /// their recorded content.
  Future<void> saveAll() async {
    if (state.active?.isDirty ?? false) await _activeEditor.save();
    for (final document
        in state.documents
            .where((d) => d.isDirty && !d.isUnreadable)
            .toList()) {
      await save(document.filePath, document.content);
    }
  }

  /// Text content of [filePath]; empty for images, sounds and missing
  /// files; a placeholder, flagged unreadable, for a file too big or not
  /// readable as text.
  Future<({String content, bool isUnreadable})> _readContent(
    String filePath,
  ) async {
    if (FileTypeUtils.viewKindOf(filePath).isMedia) {
      return (content: '', isUnreadable: false);
    }
    try {
      if (!await _reader.exists(filePath)) {
        return (content: '', isUnreadable: false);
      }
      final text = await _reader.tryRead(filePath);
      return text == null
          ? (content: FileContentReader.tooBigMessage, isUnreadable: true)
          : (content: text, isUnreadable: false);
    } on IOException catch (e) {
      // Unreadable, or not UTF-8 text (a FileSystemException too)
      _logger.warning('File not read: $e');
      return (content: EditorStrings.fileNotLoaded, isUnreadable: true);
    }
  }

  /// Whether the open [filePath]'s text couldn't be read, its content a
  /// placeholder that must not be saved over it.
  bool _isUnreadable(String filePath) {
    final index = state.indexOf(filePath);
    return index != OpenDocuments.noActiveDocument &&
        state.documents[index].isUnreadable;
  }
}
