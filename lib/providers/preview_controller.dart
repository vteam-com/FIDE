import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:fide/models/dart_imports.dart';
import 'package:fide/models/preview_frame.dart';
import 'package:fide/models/preview_item.dart';
import 'package:fide/models/preview_pointer_phase.dart';
import 'package:fide/models/preview_scan.dart';
import 'package:fide/models/preview_scope.dart';
import 'package:fide/models/preview_settings.dart';
import 'package:fide/models/readable_error.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/preview_scope_notifier.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/services/file_type_utils.dart';
import 'package:fide/services/preview_generator.dart';
import 'package:fide/services/preview_host.dart';
import 'package:fide/services/preview_project_scanner.dart';
import 'package:fide/services/preview_registry.dart';
import 'package:fide/services/preview_scanner.dart';
import 'package:fide/services/preview_size_fixer.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

part 'preview_controller.preview_frames.dart';
part 'preview_controller.preview_state.dart';

/// The source of the preview host FIDE copies into each project.
final previewHostSourceProvider = FutureProvider<String>(
  (_) => rootBundle.loadString('assets/preview_host/main.dart.tmpl'),
);

/// The live previews of the file selected, kept for the open project.
final previewControllerProvider =
    NotifierProvider<PreviewController, PreviewState>(PreviewController.new);

/// Runs the Preview panel: scans the selected file, or the whole project,
/// for its previews, runs the project's [PreviewHost] once there are some,
/// hot reloads it as files are saved, and keeps the frames it sends in
/// [previewFramesProvider].
///
/// For the project, only the one preview expanded is rendered, so the
/// list scales to any number of previews.
///
/// The host starts with the panel's first rendered preview and runs until
/// the project closes, so switching files or previews only reloads it.
class PreviewController extends Notifier<PreviewState> {
  /// Most preview errors kept.
  static const int _maxLogs = 20;

  /// Narrowest a preview without a width of its own lays out, however
  /// narrow the panel.
  static const double _minLayoutWidth = 120;

  /// Tallest a preview without a height of its own lays out.
  static const double _maxLayoutHeight = 640;

  /// The height of a preview that sets none and has no natural height,
  /// such as a scroll view.
  static const double _fallbackLayoutHeight = 240;

  /// Width of the panel the previews don't get: the card's frame and the
  /// list's padding.
  static const double _layoutInset = 48;

  PreviewHost? _host;
  Future<void> _work = Future.value();
  PreviewSettings? _settings;
  ({double width, double devicePixelRatio, double zoom, Brightness app})?
  _viewport;
  String? _projectPath;

  @override
  PreviewState build() {
    _projectPath = ref.watch(currentProjectPathProvider);
    ref.listen(selectedFileProvider, (_, file) {
      _enqueue(() => _show(file?.path));
    });
    ref.listen(savedFilesRevisionProvider, (_, _) => _enqueue(_refresh));
    ref.listen(previewScopeProvider, (_, scope) {
      _enqueue(() => _setScope(scope));
    });
    ref.onDispose(() {
      final host = _host;
      _host = null;
      unawaited(host?.stop());
    });
    // Reads the selection when it runs, after any change made meanwhile
    _enqueue(() => _show(ref.read(selectedFileProvider)?.path));
    return PreviewState(scope: ref.read(previewScopeProvider));
  }

  /// Tells the host how wide the panel is, its pixel ratio, zoom and
  /// FIDE's brightness, so previews lay out and render to fit.
  void configure({
    required double width,
    required double devicePixelRatio,
    required double zoom,
    required Brightness appBrightness,
  }) {
    _viewport = (
      width: width,
      devicePixelRatio: devicePixelRatio,
      zoom: zoom,
      app: appBrightness,
    );
    _sendSettings();
  }

  /// Renders the previews in [brightness]: [ThemeMode.system] for each
  /// preview's own, else FIDE's.
  void setBrightness(ThemeMode brightness) {
    state = state.copyWith(brightness: brightness);
    _sendSettings();
  }

  /// Forwards a pointer event at [position], in logical pixels of the
  /// preview at [index].
  void pointer(
    int index,
    PreviewPointerPhase phase,
    Offset position, {
    Offset scroll = Offset.zero,
  }) {
    _host?.pointer(
      index,
      phase.name,
      position.dx,
      position.dy,
      dx: scroll.dx,
      dy: scroll.dy,
    );
  }

  /// Lays out the preview at [index] with its width ([Axis.horizontal])
  /// or height ([Axis.vertical]) at [length], or Auto when [length] is
  /// null, until the code sets it with [fixSize] or a restart resets it.
  void resize(int index, Axis axis, double? length) =>
      _host?.resize(index, axis, length);

  /// Hot restarts the previews, resetting their state, or starts them
  /// again when they stopped.
  void restart() => _enqueue(() async {
    final host = _host;
    if (host == null) return _refresh();
    state = state.copyWith(status: PreviewStatus.reloading, message: '');
    _finishReload(await host.restart());
  });

  /// Expands the project preview [label] of file [path], collapsing the
  /// one expanded, and renders it; collapses it when it is expanded.
  void toggle(String path, String label) {
    final key = (path: path, label: label);
    state = state.copyWith(
      expanded: (key: state.expanded == key ? null : key),
      items: const [],
    );
    _enqueue(_renderProject);
  }

  /// Forgets the errors the previews reported.
  void clearLogs() => state = state.copyWith(logs: const []);

  /// Forgets why the previews failed, until they fail again.
  void clearFailure() => state = state.copyWith(message: '');

  /// Adds a preview to the file for each widget that has none, by code
  /// alone (see [PreviewGenerator]); the saved file then reloads the
  /// previews, and the widgets it couldn't preview show why. Returns what
  /// was generated.
  Future<PreviewGeneration?> generatePreviews() async {
    final path = state.previewPath;
    final project = _projectPath;
    if (path == null || project == null) return null;
    state = state.copyWith(isGenerating: true, skipped: const []);
    PreviewGeneration? generation;
    try {
      final content = await ref.read(fileContentReaderProvider).read(path);
      final result = generation = await const PreviewGenerator().generateFile(
        projectPath: project,
        path: path,
        content: content,
      );
      if (result.added.isNotEmpty) {
        // Written only over the content it was generated from
        await _editFile(
          path,
          (current) => current == content ? result.content : null,
        );
      }
      if (ref.mounted && state.previewPath == path) {
        state = state.copyWith(skipped: result.skipped);
      }
    } finally {
      if (ref.mounted) state = state.copyWith(isGenerating: false);
    }
    return generation;
  }

  /// Writes the size [item] renders at, as its latest [frame] shows, in its
  /// annotation in [path]: its width and height fixed, or Auto, as the
  /// user set them; the saved file then reloads the previews.
  Future<void> fixSize(
    String path,
    PreviewItem item,
    PreviewFrame frame,
  ) async {
    await _editFile(
      path,
      (content) => const PreviewSizeFixer().withSize(
        content,
        label: item.function,
        annotation: item.annotation,
        width: frame.fixedWidth,
        height: frame.fixedHeight,
      ),
    );
  }

  /// Rewrites [path] with what [edit] makes of its content, formatted,
  /// through the editor's project-wide edits; nothing when [edit] returns
  /// null.
  Future<void> _editFile(
    String path,
    String? Function(String content) edit,
  ) async {
    await ref
        .read(openDocumentsProvider.notifier)
        .applyFileEdit(path, edit, formatter: ref.read(codeFormatterProvider));
  }

  /// Runs [job] after the jobs before it, so starts and reloads never
  /// overlap.
  void _enqueue(Future<void> Function() job) {
    _work = _work.then((_) => ref.mounted ? job() : null).catchError((
      Object error,
    ) {
      if (ref.mounted) {
        state = state.copyWith(
          status: PreviewStatus.failed,
          message: ReadableError.describe(error),
        );
      }
    });
  }

  /// Lists the previews of [scope].
  Future<void> _setScope(PreviewScope scope) async {
    if (scope == state.scope) return;
    state = state.copyWith(
      scope: scope,
      items: const [],
      message: '',
      status: PreviewStatus.reloading,
    );
    await _refresh();
  }

  /// Shows the previews of [path] when listing the file's.
  Future<void> _show(String? path) async {
    if (state.scope == PreviewScope.project) {
      // Kept for when the panel lists the file's previews again
      state = state.copyWith(filePath: path);
      return;
    }
    if (path == null || !FileTypeUtils.isDartFile(path)) {
      state = _fresh(path, PreviewStatus.noFile);
      return;
    }
    if (path != state.filePath) state = _fresh(path, PreviewStatus.reloading);
    await _refresh();
  }

  /// A state for [path] at [status], keeping the panel's settings and the
  /// errors reported.
  PreviewState _fresh(String? path, PreviewStatus status) => PreviewState(
    filePath: path,
    status: status,
    brightness: state.brightness,
    logs: state.logs,
    scope: state.scope,
  );

  /// Scans the file, or the project, again and renders its previews as
  /// saved.
  Future<void> _refresh() =>
      state.scope == PreviewScope.project ? _refreshProject() : _refreshFile();

  /// Scans the file shown again and renders its previews: for a part,
  /// those of its library.
  Future<void> _refreshFile() async {
    final selected = state.filePath;
    if (selected == null || !FileTypeUtils.isDartFile(selected)) {
      state = state.copyWith(status: PreviewStatus.noFile);
      return;
    }
    final content = await ref.read(fileContentReaderProvider).read(selected);
    var scan = const PreviewScanner().scan(content);
    final library = await _libraryOf(selected, scan);
    if (!ref.mounted || state.filePath != selected) return;
    state = state.copyWith(libraryPath: (path: library?.path));
    final path = library?.path ?? selected;
    scan = library?.scan ?? scan;
    if (scan.isPart || scan.previews.isEmpty) {
      state = state.copyWith(
        scan: scan,
        status: scan.isPart ? PreviewStatus.part : PreviewStatus.noPreviews,
        items: const [],
        message: '',
      );
      return;
    }
    await _render(path, scan);
  }

  /// The library the part file at [path], scanned as [scan], belongs to,
  /// scanned; null when [path] is no part, or its library can't be found
  /// or read.
  Future<({String path, PreviewScan scan})?> _libraryOf(
    String path,
    PreviewScan scan,
  ) async {
    final uri = scan.partOf;
    final project = _projectPath;
    if (uri == null || project == null) return null;
    final library = projectFileOfUri(
      uri,
      from: path,
      projectPath: project,
      packageName: await ref
          .read(projectConfigReaderProvider)
          .packageName(project),
    );
    final reader = ref.read(fileContentReaderProvider);
    if (library == null || !await reader.exists(library)) return null;
    try {
      final libraryScan = const PreviewScanner().scan(
        await reader.read(library),
      );
      return libraryScan.isPart ? null : (path: library, scan: libraryScan);
    } on FileSystemException {
      return null;
    }
  }

  /// Scans the project again for its previews and renders the one
  /// expanded, if it still exists.
  Future<void> _refreshProject() async {
    final project = _projectPath;
    if (project == null) return;
    state = state.copyWith(isScanning: true);
    final files = await const PreviewProjectScanner().scan(project);
    if (!ref.mounted || state.scope != PreviewScope.project) return;
    final expanded = state.expanded;
    final stillThere =
        expanded != null &&
        files.any(
          (file) =>
              file.path == expanded.path &&
              file.scan.previews.any((d) => d.label == expanded.label),
        );
    state = state.copyWith(
      projectFiles: files,
      isScanning: false,
      expanded: stillThere ? null : (key: null),
    );
    await _renderProject();
  }

  /// Renders the one project preview expanded; with none, empties the
  /// host so it renders nothing.
  Future<void> _renderProject() async {
    final project = _projectPath;
    if (project == null || state.scope != PreviewScope.project) return;
    final expanded = state.expanded;
    final file = expanded == null
        ? null
        : state.projectFiles.where((f) => f.path == expanded.path).firstOrNull;
    if (expanded == null || file == null) {
      state = state.copyWith(
        items: const [],
        message: '',
        status: state.projectFiles.isEmpty
            ? PreviewStatus.noPreviews
            : PreviewStatus.ready,
      );
      final host = _host;
      if (host != null) {
        await (await _registry(project)).writeEmptyRegistry();
        await host.reload();
      }
      return;
    }
    await _render(expanded.path, file.scan.only(expanded.label));
  }

  /// Renders the previews [scan] found in [path], starting the host or
  /// hot reloading it.
  Future<void> _render(String path, PreviewScan scan) async {
    final project = _projectPath;
    if (project == null) return;
    final registry = await _registry(project);
    await registry.writeRegistry(path, scan);
    final host = _host;
    if (host == null) {
      await _start(registry, scan);
      return;
    }
    state = state.copyWith(
      scan: scan,
      status: PreviewStatus.reloading,
      message: '',
    );
    _finishReload(await host.reload());
  }

  /// Starts the host of the project [registry] belongs to, for [scan].
  Future<void> _start(PreviewRegistry registry, PreviewScan scan) async {
    state = state.copyWith(
      scan: scan,
      status: PreviewStatus.starting,
      message: '',
    );
    await registry.writeHost(await ref.read(previewHostSourceProvider.future));
    final host = PreviewHost(
      runner: ref.read(processRunnerProvider),
      projectPath: registry.projectPath,
      onPreviews: _onPreviews,
      onFrame: _onFrame,
      onLog: _onLog,
      onExit: _onExit,
    );
    _host = host;
    final settings = _settings;
    if (settings != null) host.configure(settings);
    try {
      await host.start();
    } on Object catch (error) {
      _host = null;
      await host.stop();
      if (!ref.mounted) return;
      state = state.copyWith(
        status: PreviewStatus.failed,
        message: ReadableError.describe(error),
      );
      return;
    }
    if (!ref.mounted) {
      await host.stop();
      return;
    }
    state = state.copyWith(status: PreviewStatus.ready);
  }

  /// The registry of the project at [projectPath], with its generated
  /// localizations when they exist.
  Future<PreviewRegistry> _registry(String projectPath) async {
    final config = ref.read(projectConfigReaderProvider);
    final name = await config.packageName(projectPath);
    final l10n = await config.l10nConfig(projectPath);
    final hasL10n =
        !l10n.syntheticPackage &&
        await File(l10n.generatedPathIn(projectPath)).exists();
    return PreviewRegistry(
      projectPath: projectPath,
      packageName: name ?? p.basename(projectPath),
      l10n: hasL10n ? l10n : null,
    );
  }

  /// Shows the outcome of a reload: [error] when it failed.
  void _finishReload(String? error) {
    if (!ref.mounted) return;
    state = state.copyWith(
      status: error == null ? PreviewStatus.ready : PreviewStatus.failed,
      message: error ?? '',
    );
  }

  /// Sends the host the settings for the panel's viewport and the
  /// brightness picked, when they changed.
  void _sendSettings() {
    final viewport = _viewport;
    if (viewport == null) return;
    final settings = PreviewSettings(
      pixelRatio: viewport.devicePixelRatio * viewport.zoom,
      maxWidth: max(
        _minLayoutWidth,
        (viewport.width - _layoutInset) / viewport.zoom,
      ),
      maxHeight: _maxLayoutHeight,
      fallbackHeight: _fallbackLayoutHeight,
      brightness: switch (state.brightness) {
        ThemeMode.system => null,
        ThemeMode.light => Brightness.light,
        ThemeMode.dark => Brightness.dark,
      },
      fallbackBrightness: viewport.app,
    );
    if (settings == _settings) return;
    _settings = settings;
    _host?.configure(settings);
  }

  /// Shows the [items] the host lists as [generation].
  void _onPreviews(int generation, List<PreviewItem> items) {
    if (!ref.mounted) return;
    final previous = state.items;
    // Keep the last frames until new ones arrive, so cards don't blink
    ref
        .read(previewFramesProvider.notifier)
        .reset(
          items.length,
          (index) =>
              previous.elementAtOrNull(index)?.function ==
              items[index].function,
        );
    state = state.copyWith(generation: generation, items: items);
  }

  /// Shows [frame] on its preview, unless it is from an older list; the
  /// panel's state stays as is, so only the preview's card repaints.
  void _onFrame(PreviewFrame frame) {
    if (!ref.mounted || frame.generation != state.generation) return;
    final count = state.items.length;
    if (frame.index >= count) return;
    ref.read(previewFramesProvider.notifier).show(frame, count);
  }

  /// Keeps an error the previews reported, the latest [_maxLogs] only.
  void _onLog(String message) {
    if (!ref.mounted) return;
    final logs = [...state.logs, message];
    state = state.copyWith(
      logs: logs.skip(max(0, logs.length - _maxLogs)).toList(),
    );
  }

  /// Reports the host stopped by itself, with its last [output].
  void _onExit(String output) {
    _host = null;
    if (!ref.mounted) return;
    state = state.copyWith(
      status: PreviewStatus.failed,
      message: 'The preview host stopped.\n$output',
    );
  }
}
