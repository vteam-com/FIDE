import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/open_project.dart';
import 'package:fide/models/project_node.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/services/file_system_watcher.dart';
import 'package:fide/services/loading_progress.dart';
import 'package:fide/services/project_config_reader.dart';
import 'package:fide/services/project_state_sink.dart';
import 'package:fide/services/project_tree_reader.dart';
import 'package:logging/logging.dart';

/// Opens a project's file tree and watches it, publishing it through a
/// [ProjectStateSink]; the trees look up each file's Git status when
/// shown (`gitFileStatusProvider`).
///
/// `ProjectManager` owns the project lifecycle: it unloads the previous
/// project (closing its documents) before [loadProject] and remembers the
/// opened one.
class ProjectService {
  final Logger _logger = Logger('ProjectService');

  final ProjectStateSink _stateSink;
  final FileSystemWatcher _fileSystemWatcher;
  final ProjectTreeLoader _loadTree;
  final ProjectConfigReader _config;

  ProjectNode? _currentProjectRoot;

  /// Creates a service publishing through [_stateSink], watching with
  /// [_fileSystemWatcher], reading the tree with [_loadTree] and the
  /// pubspec with [_config].
  ProjectService(
    this._stateSink,
    this._fileSystemWatcher,
    this._config, {
    required this._loadTree,
  });

  /// Check if a directory is a valid Flutter project
  Future<bool> _isFlutterProject(String directoryPath) async {
    try {
      final paths = ProjectPaths(directoryPath);
      if (!await Directory(paths.libDir).exists()) return false;
      return (await _config.pubspec(directoryPath))?.isFlutter ?? false;
    } on IOException catch (e) {
      // A folder that can't be read is no project FIDE can open
      _logger.warning('Not readable as a Flutter project: $e');
      return false;
    } on FormatException catch (e) {
      // A pubspec.yaml that isn't YAML: no Flutter project to open
      _logger.warning('Not readable as a Flutter project: $e');
      return false;
    }
  }

  /// Opens the Flutter project at [directoryPath], reporting each step to
  /// [progress]: validates it, reads its tree, watches it and publishes
  /// it. Returns whether it opened.
  Future<bool> loadProject(
    String directoryPath,
    LoadingProgress progress,
  ) async {
    _logger.info('Loading project: $directoryPath');
    try {
      final opened =
          await progress.step(
            ProjectStrings.validatingFlutterProject,
            () => _isFlutterProject(directoryPath),
          ) &&
          await progress.step(ProjectStrings.loadingProjectStructure, () async {
            _currentProjectRoot = await _loadTree(directoryPath);
            return true;
          }) &&
          await progress.step(
            ProjectStrings.settingUpFileSystemWatcher,
            _watch,
          ) &&
          await progress.step(ProjectStrings.updatingApplicationState, () {
            _publish(directoryPath);
            return true;
          });
      if (!opened) {
        _logger.warning('Not a valid Flutter project: $directoryPath');
        return false;
      }
    } on IOException catch (e) {
      // A tree that can't be read or watched: the project stays closed
      _logger.severe('Error loading project: $e');
      return false;
    }

    _logger.info(
      'Project loaded: $directoryPath, '
      '${_countFiles(_currentProjectRoot!)} files',
    );
    return true;
  }

  /// Watches the current tree for incremental updates.
  bool _watch() {
    _fileSystemWatcher.initialize(_currentProjectRoot!, _notifyProjectUpdated);
    return true;
  }

  /// Publishes the project at [directoryPath] and its current tree.
  void _publish(String directoryPath) {
    _stateSink.setOpenProject(
      OpenProject(path: directoryPath, root: _currentProjectRoot!),
    );
  }

  /// Stops watching the current project and clears it from the state.
  void unloadProject() {
    _logger.info('Unloading project...');
    _fileSystemWatcher.dispose();
    _currentProjectRoot = null;
    _stateSink.setOpenProject(null);
    _stateSink.clearSelectedFile();
  }

  /// Bumps the tree revision so tree views rebuild over the same root;
  /// nothing once the project is unloaded or the service [dispose]d.
  void _notifyProjectUpdated() {
    if (_currentProjectRoot != null) _stateSink.bumpProjectTreeRevision();
  }

  /// Count total files in the project (for debugging)
  int _countFiles(ProjectNode node) {
    int count = node.isFile ? 1 : 0;
    for (final child in node.children) {
      count += _countFiles(child);
    }
    return count;
  }

  /// Stops watching, so no update reaches the sink after its provider is
  /// gone, and forgets the project.
  void dispose() {
    _fileSystemWatcher.dispose();
    _currentProjectRoot = null;
  }
}

/// Isolate function for heavy file enumeration (runs off main thread)
/// Loads a project's full file tree from its root directory path.
typedef ProjectTreeLoader = Future<ProjectNode> Function(String directoryPath);

/// Default [ProjectTreeLoader]: enumerates the tree in a background isolate
/// so large projects don't block the UI.
Future<ProjectNode> loadProjectTreeInIsolate(String directoryPath) {
  return Isolate.run(() => _enumerateProjectStructureInIsolate(directoryPath));
}

/// [ProjectTreeLoader] that enumerates on the calling isolate, for tests
/// where spawning isolates is unavailable or unreliable.
Future<ProjectNode> loadProjectTreeInline(String directoryPath) async {
  return _enumerateProjectStructureInIsolate(directoryPath);
}

ProjectNode _enumerateProjectStructureInIsolate(String directoryPath) {
  const reader = ProjectTreeReader();
  final root = reader.nodeForSync(Directory(directoryPath));
  reader.loadTreeSync(root);
  return root;
}
