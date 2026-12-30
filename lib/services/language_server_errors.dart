import 'dart:io';

import 'package:analyzer/source/line_info.dart';
import 'package:code_forge/code_forge.dart';
import 'package:fide/constants/data_keys.dart';
import 'package:fide/models/compile_error.dart';
import 'package:fide/models/offered_fix.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/models/text_edit.dart';
import 'package:fide/services/compile_error_source.dart';
import 'package:fide/services/dart_language_server.dart';
import 'package:fide/services/login_shell_environment.dart';
import 'package:path/path.dart' as p;

/// The compile errors of a project and the fixes offered for each, as a
/// Dart language server of its own tells them: the editor's sees files as
/// typed, unsaved edits included, where a fix edits the files on disk.
class LanguageServerErrors implements CompileErrorSource {
  LanguageServerErrors._(this._server);

  /// What FIDE tells the server it reads: each fix whole, its edits
  /// included, not as a command to run, which CodeForge's introduction
  /// never says.
  static const Map<String, dynamic> _capabilities = {
    'workspace': {
      'configuration': true,
      'workspaceEdit': {'documentChanges': true},
    },
    'textDocument': {
      'codeAction': {
        'codeActionLiteralSupport': {
          'codeActionKind': {
            'valueSet': [_quickFixes],
          },
        },
      },
    },
  };

  /// The kind of every fix of a diagnostic.
  static const String _quickFixes = 'quickfix';

  /// What the server puts between an error's problem and how to fix it,
  /// where `dart analyze` puts a space.
  static const String _correctionSeparator = '\n';

  final DartLanguageServer _server;

  /// What the server published of each error [errors] last told.
  final Map<CompileError, PublishedDiagnostic> _told = {};

  /// The files read since [errors] was last called, by path.
  final Map<String, _FileText> _texts = {};

  /// Starts the analysis of the project at [projectPath] with the Dart
  /// tool [dart], setting the variables [environment] reads on it, and
  /// waits for it to have read the whole project; throws when it can't
  /// start.
  static Future<LanguageServerErrors> start(
    String projectPath, {
    required String dart,
    required EnvironmentLoader environment,
  }) async {
    final server = await DartLanguageServer.start(
      dart: dart,
      projectPath: projectPath,
      environment: environment,
      introduce: _introduce,
    );
    await server.analyzed;
    return LanguageServerErrors._(server);
  }

  /// Introduces FIDE to the server of [config] as reading its fixes.
  static Future<void> _introduce(LspStdioConfig config) async {
    final folder = config.toFileUri(config.workspacePath, directory: true);
    await config.sendRequest(
      method: 'initialize',
      params: {
        'processId': pid,
        'rootUri': folder,
        'workspaceFolders': [
          {'uri': folder, 'name': p.basename(config.workspacePath)},
        ],
        'capabilities': _capabilities,
      },
    );
    await config.sendNotification(method: 'initialized', params: const {});
  }

  @override
  Future<List<CompileError>?> errors({Future<void>? stop}) async {
    _told.clear();
    _texts.clear();
    if (!await _server.settled(stop: stop)) return null;
    for (final (path, diagnostic) in _server.diagnostics.errors.toList()) {
      if (await _errorOf(path, diagnostic) case final error?) {
        _told[error] = diagnostic;
      }
    }
    // In the project's order, whichever file the server told first
    return [..._told.keys]..sort(
      (a, b) =>
          a.path == b.path ? a.offset - b.offset : a.path.compareTo(b.path),
    );
  }

  @override
  Future<List<OfferedFix>> fixesOf(CompileError error) async {
    final diagnostic = _told[error];
    if (diagnostic == null) return const [];
    var actions = await _actionsOn(error.path, diagnostic);
    if (actions.isEmpty) {
      // The server also answers nothing when its file watcher notices, a
      // moment late, a file it has read again already
      await _server.settled();
      actions = await _actionsOn(error.path, diagnostic);
    }
    return [
      for (final action in actions)
        if (action
            case {
              'kind': final String kind,
              'title': final String title,
              'diagnostics': final List<dynamic> fixed,
              'edit': {'documentChanges': final List<dynamic> changes},
            }
            when kind.startsWith(OfferedFix.kindPrefix))
          // Not a fix of another diagnostic on its line
          if (fixed.any((one) => _isOn(one, diagnostic)))
            OfferedFix(
              kind: kind.substring(OfferedFix.kindPrefix.length),
              title: title,
              edits: await _editsOf(changes),
            ),
    ];
  }

  @override
  void didWrite(Iterable<String> paths) => _server.didWrite(paths);

  @override
  void dispose() => _server.dispose();

  /// What the server offers to do about [diagnostic] of the file at [path],
  /// and about the others where it is.
  Future<List<dynamic>> _actionsOn(
    String path,
    PublishedDiagnostic diagnostic,
  ) async {
    final answer = await _server.config.sendRequest(
      method: 'textDocument/codeAction',
      params: {
        'textDocument': {'uri': _server.config.toFileUri(path)},
        'range': diagnostic.range,
        'context': {
          'diagnostics': const <Object>[],
          'only': const [_quickFixes],
        },
      },
    );
    final actions = answer['result'];
    return actions is List ? actions : const [];
  }

  /// The error [diagnostic] of the file at [path] tells; null for one no
  /// code can be shown for.
  Future<CompileError?> _errorOf(
    String path,
    PublishedDiagnostic diagnostic,
  ) async {
    final text = await _textOf(path);
    final span = text.spanOf(diagnostic.range);
    if (span == null) return null;
    final (start, end) = span;
    final place = text.lines.getLocation(start);
    return CompileError(
      location: SourceLocation(
        path,
        place.lineNumber,
        column: place.columnNumber,
      ),
      offset: start,
      subject: text.content.substring(start, end),
      code: diagnostic.code ?? '',
      message: diagnostic.message.replaceFirst(_correctionSeparator, ' '),
    );
  }

  /// The text of the file at [path], read once per [errors].
  Future<_FileText> _textOf(String path) async =>
      _texts[path] ??= await _FileText.read(path);

  /// Whether [fixed], a diagnostic a fix is offered for, is [diagnostic]:
  /// the same name at the same place.
  static bool _isOn(Object? fixed, PublishedDiagnostic diagnostic) =>
      fixed is Map &&
      fixed['code'] == diagnostic.code &&
      '${fixed['range']}' == '${diagnostic.range}';

  /// The edits of [changes], what the server tells of each file's, by the
  /// file's absolute path.
  Future<Map<String, List<TextEdit>>> _editsOf(List<dynamic> changes) async {
    final edits = <String, List<TextEdit>>{};
    for (final change in changes) {
      if (change case {
        'textDocument': {'uri': final String uri},
        'edits': final List<dynamic> written,
      }) {
        final path = p.normalize(Uri.parse(uri).toFilePath());
        final text = await _textOf(path);
        for (final edit in written) {
          if (edit case {
            'range': final Map<String, dynamic> range,
            'newText': final String replacement,
          }) {
            if (text.spanOf(range) case (final start, final end)) {
              (edits[path] ??= []).add(TextEdit.range(start, end, replacement));
            }
          }
        }
      }
    }
    return edits;
  }
}

/// A file's text, where the server's lines and characters are found.
class _FileText {
  _FileText(this.content) : lines = LineInfo.fromContent(content);

  /// The text of the file at [path], empty when it isn't there.
  static Future<_FileText> read(String path) async {
    final file = File(path);
    return _FileText(await file.exists() ? await file.readAsString() : '');
  }

  /// The text.
  final String content;

  /// Where its lines start.
  final LineInfo lines;

  /// The offsets of the start and the end of [range], as the server tells
  /// it, from 0; null for one outside the text.
  (int, int)? spanOf(Map<String, dynamic> range) {
    final start = _offsetOf(range['start']);
    final end = _offsetOf(range['end']);
    return start == null || end == null || end < start ? null : (start, end);
  }

  /// The offset of [place], as the server tells it; null outside the text.
  int? _offsetOf(Object? place) {
    if (place
        case {DataKeys.line: final int line, 'character': final int character}
        when line < lines.lineCount) {
      final offset = lines.getOffsetOfLine(line) + character;
      return offset <= content.length ? offset : null;
    }
    return null;
  }
}
