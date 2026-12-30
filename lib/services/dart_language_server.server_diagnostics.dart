part of 'dart_language_server.dart';

/// The diagnostics a language server last published for each file of a
/// project: it reports on every file it analyzes, not only the one an
/// editor shows. Listeners are told each time a file's change.
class ServerDiagnostics extends ChangeNotifier {
  /// Creates the diagnostics of the project at [projectPath], none yet.
  ServerDiagnostics(String projectPath)
    : _projectPath = p.normalize(projectPath);

  /// What the server puts between a diagnostic's problem and how to fix
  /// it, where `dart analyze` puts a space.
  static const String _correctionSeparator = '\n';

  /// Each file's diagnostics, by normalized path; files without any are
  /// left out.
  final Map<String, List<PublishedDiagnostic>> _byFile = {};

  final String _projectPath;

  /// Whether the server analyzes [filePath]: a Dart file of the project.
  bool analyzes(String filePath) =>
      FileTypeUtils.isDartFile(filePath) &&
      p.isWithin(_projectPath, p.normalize(filePath));

  /// The diagnostics last published for [filePath], in the server's
  /// order; the same list until the server publishes the file's again.
  List<LspErrors> of(String filePath) =>
      _byFile[p.normalize(filePath)] ?? const [];

  /// The compile errors last published, each with its file's absolute
  /// path.
  Iterable<(String, PublishedDiagnostic)> get errors sync* {
    for (final MapEntry(key: path, value: diagnostics) in _byFile.entries) {
      for (final diagnostic in diagnostics) {
        if (LspSeverity.of(diagnostic.severity) == LspSeverity.error) {
          yield (path, diagnostic);
        }
      }
    }
  }

  /// Every diagnostic last published for a file of the project, as
  /// `dart analyze` run in the project's folder would print it: its
  /// problem and how to fix it on one line, joined by a space, where the
  /// server joins them by a line break; null when one is a hint or has no
  /// name, which `dart analyze` never prints.
  List<PrintedDiagnostic>? get printed {
    final printed = <PrintedDiagnostic>[];
    for (final MapEntry(key: path, value: diagnostics) in _byFile.entries) {
      if (!p.isWithin(_projectPath, path)) continue;
      for (final diagnostic in diagnostics) {
        // A hint, which dart analyze never prints, has no tone printed
        final tone = switch (LspSeverity.of(diagnostic.severity)) {
          LspSeverity.hint || null => null,
          final severity => severity.tone,
        };
        final code = diagnostic.code;
        if (tone == null || code == null) return null;
        if (diagnostic.range case {
          'start': {'line': final int line, 'character': final int column},
        }) {
          printed.add(
            PrintedDiagnostic(
              tone: tone,
              location: SourceLocation(path, line + 1, column: column + 1),
              message: diagnostic.message.replaceFirst(
                _correctionSeparator,
                ' ',
              ),
              code: code,
              contexts: diagnostic.contexts,
            ),
          );
        } else {
          return null;
        }
      }
    }
    return printed;
  }

  /// The place a diagnostic's related information [related] points at,
  /// at its 1-based line and column; null when it isn't one in a file.
  static PrintedContext? _contextOf(Object? related) {
    if (related case {
      'message': final String message,
      'location': {
        'uri': final String uri,
        'range': {
          'start': {'line': final int line, 'character': final int column},
        },
      },
    }) {
      final file = Uri.tryParse(uri);
      if (file == null || !file.isScheme(DataKeys.fileScheme)) return null;
      return PrintedContext(
        location: SourceLocation(
          p.normalize(file.toFilePath()),
          line + 1,
          column: column + 1,
        ),
        message: message,
      );
    }
    return null;
  }

  /// Records the `textDocument/publishDiagnostics` notice [params]: a
  /// file's URI and its diagnostics, which replace those it had.
  void publish(Map<String, dynamic> params) {
    final uri = Uri.tryParse('${params['uri']}');
    if (uri == null || !uri.isScheme(DataKeys.fileScheme)) return;
    final path = p.normalize(uri.toFilePath());
    final items = params['diagnostics'];
    final diagnostics = [
      for (final item in items is List ? items : const [])
        if (item case {
          'range': final Map<String, dynamic> range,
          'message': final String message,
        })
          PublishedDiagnostic(
            severity: item['severity'] as int? ?? LspSeverity.error.code,
            range: range,
            message: message,
            code: item['code'] is String ? item['code'] as String : null,
            contexts: [
              for (final related in switch (item['relatedInformation']) {
                final List<dynamic> related => related,
                _ => const [],
              })
                ?_contextOf(related),
            ],
          ),
    ];
    if (diagnostics.isEmpty) {
      if (_byFile.remove(path) == null) return;
    } else {
      _byFile[path] = diagnostics;
    }
    notifyListeners();
  }
}
