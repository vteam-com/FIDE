import 'dart:async';
import 'dart:io';

import 'package:code_forge/code_forge.dart';
import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/core_constants.dart';
import 'package:fide/constants/data_keys.dart';
import 'package:fide/models/dart_analysis.printed_context.dart';
import 'package:fide/models/dart_analysis.printed_diagnostic.dart';
import 'package:fide/models/lsp_severity.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/services/file_type_utils.dart';
import 'package:fide/services/login_shell_environment.dart';
import 'package:fide/services/project_diagnostics_source.dart';
import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';
import 'package:path/path.dart' as p;

part 'dart_language_server.analyzer_status.dart';
part 'dart_language_server.published_diagnostic.dart';
part 'dart_language_server.server_diagnostics.dart';

/// The Dart SDK's analysis server (`dart language-server`) for one
/// project: the code editor asks it for completions, hover documentation
/// and parameter hints, and it reports the [diagnostics] of the code as
/// typed, unsaved edits included.
///
/// The editor's [CodeForgeController] talks to it through [config]. The
/// server's own requests are answered here, as it waits for its settings
/// before analyzing anything, whether an editor is open yet or not. It
/// runs until [dispose].
///
/// Its diagnostics of the whole project stand in for a `dart analyze` run
/// once settled ([settledDiagnostics]): it is told which files FIDE wrote
/// ([didWrite]), as its own file watcher may notice them late.
class DartLanguageServer implements ProjectDiagnosticsSource {
  DartLanguageServer._(this._config, String projectPath)
    : diagnostics = ServerDiagnostics(projectPath) {
    _messages = _config.responses.listen(_onMessage);
    unawaited(_config.exitCode.then(_onExit));
  }

  /// Arguments of the Dart tool running the server over stdin and stdout.
  static const List<String> arguments = ['language-server', '--protocol=lsp'];

  /// The LSP features the editor uses: completion and parameter hints.
  /// FIDE does the others itself (folding, Go to Definition, rename, quick
  /// fixes, the light bulb at the caret) or keeps its own look (syntax
  /// colors). No hover card: it covered the line pointed at.
  static const LspClientCapabilities capabilities = LspClientCapabilities(
    semanticHighlighting: false,
    hoverInfo: false,
    codeAction: false,
    documentColor: false,
    documentHighlight: false,
    codeFolding: false,
    inlayHint: false,
    goToDefinition: false,
    rename: false,
  );

  /// The LSP language id of Dart files.
  static const String languageId = 'dart';

  /// The server's request for the client's settings, which it waits for
  /// before analyzing.
  static const String _configurationRequest = 'workspace/configuration';

  /// The server's notice of a file's diagnostics.
  static const String _publishDiagnostics = 'textDocument/publishDiagnostics';

  /// The server's notice of whether it is analyzing.
  static const String _analyzerStatus = r'$/analyzerStatus';

  /// The notice showing the server a file's text, which it then analyzes
  /// instead of the file on disk.
  static const String _didOpen = 'textDocument/didOpen';

  /// The notice that a file shown is no longer, so the server reads it
  /// again from disk.
  static const String _didClose = 'textDocument/didClose';

  /// The request answered once the server has resolved a file with its
  /// latest text: asked of each file it read again, its answer tells the
  /// server took the new text in.
  static const String _hover = 'textDocument/hover';

  /// The version of a file [_didOpen] shows the server to have it read
  /// the file again: the first, as it is closed at once.
  static const int _reopenedVersion = 1;

  /// The start of a file, where [_hover] asks.
  static const Map<String, int> _fileStart = {'line': 0, 'character': 0};

  final LspStdioConfig _config;

  final AnalyzerStatus _status = AnalyzerStatus();

  /// The file each editor shows the server, by its controller.
  final Map<CodeForgeController, String> _shown = {};

  /// The Dart files of the project written since the server last read
  /// them again, by absolute path.
  final Set<String> _written = {};

  int _lateWrites = 0;

  /// What the server last reported for each file of the project.
  final ServerDiagnostics diagnostics;

  bool _isDisposed = false;

  final Logger _logger = Logger(LocalizationStrings.dartLanguageServer);

  late final StreamSubscription<Map<String, dynamic>> _messages;

  /// The connection a [CodeForgeController] is given to use the server.
  LspConfig get config => _config;

  /// Completes with the exit code once the server stops, by itself or
  /// through [dispose].
  Future<int> get exited => _config.exitCode;

  /// Starts the server of the project at [projectPath] with the Dart tool
  /// [dart], setting the variables [environment] reads on it, such as the
  /// login shell's `PATH` ([LoginShellEnvironment.load]), and waits for it
  /// to be ready; throws when it can't start or doesn't answer within
  /// [AppDuration.languageServerStart]. [introduce] tells the server what
  /// FIDE reads of it, by default what CodeForge's editor does.
  static Future<DartLanguageServer> start({
    required String dart,
    required String projectPath,
    required EnvironmentLoader environment,
    Future<void> Function(LspStdioConfig config)? introduce,
  }) async {
    final config = await LspStdioConfig.start(
      executable: dart,
      args: arguments,
      workspacePath: projectPath,
      languageId: languageId,
      capabilities: capabilities,
      environment: await environment(),
    );
    // Listening before it starts, to answer its first requests
    final server = DartLanguageServer._(config, projectPath);
    try {
      await (introduce?.call(config) ?? config.initialize()).timeout(
        AppDuration.languageServerStart,
      );
    } catch (_) {
      server.dispose();
      rethrow;
    }
    return server;
  }

  /// Completes once the server ended its first analysis of the project, or
  /// stopped.
  Future<void> get analyzed => Future.any([_status.idle(), exited]);

  /// Whether the server analyzes [filePath]: a Dart file of the project.
  bool analyzes(String filePath) => diagnostics.analyzes(filePath);

  @override
  bool get hasAnalyzed => _status.hasAnalyzed;

  @override
  Set<String> get shownFiles => {..._shown.values};

  @override
  int get lateWrites => _lateWrites;

  /// Notes that FIDE wrote the files at [paths], so [settledDiagnostics]
  /// has the server read those of the project's Dart files again; any
  /// other counts among the [lateWrites].
  void didWrite(Iterable<String> paths) {
    for (final path in paths) {
      if (analyzes(path)) {
        _written.add(p.normalize(path));
      } else {
        _lateWrites++;
      }
    }
  }

  /// Waits at most [AppDuration.languageServerSettle].
  @override
  Future<List<PrintedDiagnostic>?> settledDiagnostics({
    Future<void>? stop,
  }) async => await settled(stop: stop) ? diagnostics.printed : null;

  /// Whether [diagnostics] are those of the project's files as they are
  /// now: waits at most [AppDuration.languageServerSettle] for the server
  /// to read again those written and to analyze what changed; false when
  /// it doesn't, can't be asked, has not analyzed the project once, or
  /// [stop] completes first.
  Future<bool> settled({Future<void>? stop}) async {
    if (_isDisposed || !hasAnalyzed) return false;
    final ended = Future.any([?stop, exited]).then((_) => false);
    return Future.any([_settlesInTime(), ended]);
  }

  /// Whether the server settles ([_settle]) within
  /// [AppDuration.languageServerSettle].
  Future<bool> _settlesInTime() async {
    try {
      await _settle().timeout(AppDuration.languageServerSettle);
      return true;
    } on Exception catch (error) {
      _logger.fine("The language server didn't settle: $error");
      return false;
    }
  }

  /// Has the server read again from disk the Dart files written since it
  /// last did, then waits until it has analyzed them and the shown files'
  /// latest text, and what depends on them.
  Future<void> _settle() async {
    final readAgain = await _readAgain();
    // Answered once each file's latest text is taken in: the server then
    // tells it is analyzing until what depends on them is analyzed too
    await Future.wait([
      for (final path in {...readAgain, ...shownFiles})
        _config.sendRequest(
          method: _hover,
          params: {
            'textDocument': {'uri': _config.toFileUri(path)},
            'position': _fileStart,
          },
        ),
    ]);
    await _status.idle();
  }

  /// Shows the server, then stops showing, each Dart file written since
  /// it last read them and no editor shows, so it reads it again from disk
  /// rather than when its file watcher notices; returns their paths. A
  /// file that can't be read counts among the [lateWrites].
  Future<List<String>> _readAgain() async {
    final paths = [..._written];
    _written.clear();
    final readAgain = <String>[];
    for (final path in paths) {
      final String text;
      try {
        text = await File(path).readAsString();
      } on FileSystemException catch (error) {
        _logger.fine("Couldn't read $path again for the server: $error");
        _lateWrites++;
        continue;
      }
      // Checked after reading, with nothing awaited before both notices
      // are queued, so an editor opening the file meanwhile keeps its own
      if (_isDisposed || shownFiles.contains(path)) continue;
      final document = {'uri': _config.toFileUri(path)};
      unawaited(
        _config.sendNotification(
          method: _didOpen,
          params: {
            'textDocument': {
              ...document,
              'languageId': languageId,
              'version': _reopenedVersion,
              'text': text,
            },
          },
        ),
      );
      unawaited(
        _config.sendNotification(
          method: _didClose,
          params: {'textDocument': document},
        ),
      );
      readAgain.add(path);
    }
    return readAgain;
  }

  /// Shows the server again, whole, the file [code] just opened, once open,
  /// if edited meanwhile: CodeForge drops the edits made while it opens a
  /// file ([AppDuration.languageServerOpen]), so the server would go on
  /// with the text loaded, then apply later edits to it. Sent once edits
  /// pause ([AppDuration.languageServerSyncPause]), so no edit CodeForge
  /// queued before reaches the server after the whole text, applied twice.
  /// Nothing is sent once [code] shows another file or the file is closed.
  ///
  /// Called each time [code] opens a file, it records the file as shown
  /// ([shownFiles]) until [close]d or [code] opens another.
  Future<void> resyncOnceOpen(CodeForgeController code) async {
    final filePath = code.openedFile;
    if (filePath == null) return;
    _shown[code] = p.normalize(filePath);
    final openedVersion = code.contentVersion;
    await Future<void>.delayed(AppDuration.languageServerOpen);
    var version = code.contentVersion;
    while (true) {
      await Future<void>.delayed(AppDuration.languageServerSyncPause);
      if (_isDisposed || code.openedFile != filePath) return;
      if (code.contentVersion == version) break;
      version = code.contentVersion;
    }
    if (version == openedVersion) return;
    try {
      await _config.updateDocument(filePath, code.text);
    } on Exception catch (error) {
      _logger.fine(
        "Couldn't show $filePath again to the language server: $error",
      );
    }
  }

  /// Stops showing [filePath], which [editor] showed, to the server,
  /// which then analyzes the file as saved instead of as the editor last
  /// showed it.
  void close(String filePath, {required CodeForgeController editor}) {
    _shown.remove(editor);
    if (_isDisposed) return;
    unawaited(_close(filePath));
  }

  /// Stops the server.
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    unawaited(_messages.cancel());
    diagnostics.dispose();
    _config.dispose();
  }

  /// Sends the closing of [filePath], logging a failure, as nothing waits
  /// for it.
  Future<void> _close(String filePath) async {
    try {
      await _config.closeDocument(filePath);
    } catch (error) {
      _logger.fine("Couldn't close $filePath in the language server: $error");
    }
  }

  /// Records the diagnostics the server publishes and answers its request
  /// for settings with none (its defaults), one per item it asks for.
  void _onMessage(Map<String, dynamic> message) {
    final params = message['params'];
    if (params is! Map<String, dynamic>) return;
    switch (message['method']) {
      case _publishDiagnostics:
        diagnostics.publish(params);
      case _analyzerStatus:
        _status.report(params);
      case _configurationRequest:
        final items = params['items'];
        unawaited(
          _config.sendResponse(message['id'] as Object, [
            for (final _ in items is List ? items : const []) const {},
          ]),
        );
    }
  }

  /// Logs that the server stopped by itself, with its [exitCode].
  void _onExit(int exitCode) {
    if (_isDisposed) return;
    _logger.warning('The Dart language server stopped (exit code $exitCode)');
  }
}
