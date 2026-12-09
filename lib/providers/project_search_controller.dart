import 'dart:async';

import 'package:fide/models/action_outcome.dart';
import 'package:fide/models/editor_search.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/project_search_state.dart';
import 'package:fide/models/readable_error.dart';
import 'package:fide/providers/analyzer_fix_controller.dart';
import 'package:fide/providers/project_editor.dart';
import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/services/blocking_task.dart';
import 'package:fide/services/chat_model.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The Search tab's search of the open project, kept while the tab is
/// closed and dropped when another project opens.
final projectSearchControllerProvider =
    NotifierProvider<ProjectSearchController, ProjectSearchState>(
      ProjectSearchController.new,
    );

/// Searches a project's source folders for text and replaces every match:
/// the Search tab's work, outside the widget so it outlives it.
class ProjectSearchController extends Notifier<ProjectSearchState> {
  /// Counts the searches started, so a slow one finishing after a newer
  /// one, or after the results were cleared, shows nothing.
  int _generation = 0;

  @override
  ProjectSearchState build() {
    // Another project's results mean nothing
    ref.watch(currentProjectPathProvider);
    _generation++;
    return ProjectSearchState.initial;
  }

  /// Drops the results, and those of any search still running.
  void clear() {
    _generation++;
    state = state.cleared();
  }

  /// Sets the options of the next search: whether it matches [matchCase]
  /// and only [wholeWord]s.
  void setOptions({bool? matchCase, bool? wholeWord}) {
    state = ProjectSearchState(
      query: state.query,
      matchCase: matchCase ?? state.matchCase,
      wholeWord: wholeWord ?? state.wholeWord,
      tree: state.tree,
      matchingFiles: state.matchingFiles,
      unlistedCount: state.unlistedCount,
      error: state.error,
      isSearching: state.isSearching,
    );
  }

  /// Searches the source folders of the project at [projectPath] for
  /// [query], trimmed, with the state's options, showing the matches once
  /// found, unless a newer search or a clear came meanwhile; an empty
  /// [query] clears the results.
  Future<void> search(String projectPath, String query) async {
    final text = query.trim();
    if (text.isEmpty) {
      clear();
      return;
    }
    final generation = ++_generation;
    final options = state;
    state = ProjectSearchState(
      query: options.query,
      matchCase: options.matchCase,
      wholeWord: options.wholeWord,
      isSearching: true,
    );
    try {
      final paths = ProjectPaths(projectPath);
      final search = ref.read(projectSearchServiceProvider);
      final hits = await search.searchFolders(
        paths.sourceDirs,
        text,
        caseSensitive: options.matchCase,
        wholeWord: options.wholeWord,
      );
      if (!ref.mounted || generation != _generation) return;
      state = ProjectSearchState(
        query: text,
        matchCase: options.matchCase,
        wholeWord: options.wholeWord,
        tree: search.toTree(hits.results, paths.root),
        matchingFiles: hits.files,
        unlistedCount: hits.total - hits.results.length,
      );
    } catch (error) {
      if (!ref.mounted || generation != _generation) return;
      state = ProjectSearchState(
        query: text,
        matchCase: options.matchCase,
        wholeWord: options.wholeWord,
        error: error,
      );
    }
  }

  /// Replaces every match of the last search with [replacement] in the
  /// files holding one, open files saved first so their unsaved edits are
  /// replaced too, then searches the project at [projectPath] again; the
  /// outcome counts the matches replaced, or says why none was. [task]'s
  /// Cancel stops it before it writes anything.
  Future<ActionOutcome> replaceAll(
    String projectPath,
    String replacement, {
    BlockingTask? task,
  }) async {
    final ProjectSearchState(:query, :matchCase, :wholeWord, :matchingFiles) =
        state;
    try {
      var count = 0;
      final files = await ref.read(projectEditorProvider).applyEdits(() async {
        final replaced = await ref
            .read(projectSearchServiceProvider)
            .replaceAll(
              matchingFiles,
              query,
              replacement,
              caseSensitive: matchCase,
              wholeWord: wholeWord,
            );
        task?.cancelToken.throwIfCancelled();
        count = replaced.count;
        return replaced.files;
      });
      return ActionOutcome.success(
        EditorSearch.replacedMessage(count, fileCount: files.length),
      );
    } on AiCancelledException {
      return const ActionOutcome.info(AnalyzerFixController.cancelledMessage);
    } catch (e) {
      return ActionOutcome.failure(
        'Replace failed: ${ReadableError.describe(e)}',
      );
    } finally {
      if (ref.mounted) unawaited(search(projectPath, query));
    }
  }
}
