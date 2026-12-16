part of 'dart_language_server.dart';

/// Whether a Dart language server is analyzing, as its `$/analyzerStatus`
/// notices tell: busy from its start, then busy each time a change makes
/// it analyze again, until it is done.
class AnalyzerStatus {
  /// The notice's field telling whether the server is analyzing.
  static const String _isAnalyzingKey = 'isAnalyzing';

  bool _isAnalyzing = true;

  bool _hasAnalyzed = false;

  /// Whether the server told it started analyzing, so a notice that it is
  /// done tells its first analysis ended.
  bool _hasStarted = false;

  final List<Completer<void>> _waiting = [];

  /// Whether the server ended its first analysis of the project, having
  /// then published the diagnostics of every file it analyzes.
  bool get hasAnalyzed => _hasAnalyzed;

  /// Whether the server is analyzing, as it last told; true until it first
  /// tells.
  bool get isAnalyzing => _isAnalyzing;

  /// Records the `$/analyzerStatus` notice [params].
  void report(Map<String, dynamic> params) {
    final isAnalyzing = params[_isAnalyzingKey];
    if (isAnalyzing is! bool) return;
    _isAnalyzing = isAnalyzing;
    if (isAnalyzing) {
      _hasStarted = true;
      return;
    }
    if (_hasStarted) _hasAnalyzed = true;
    for (final waiting in _waiting) {
      waiting.complete();
    }
    _waiting.clear();
  }

  /// Completes once the server is done analyzing: at once when it is.
  Future<void> idle() {
    if (!_isAnalyzing) return Future<void>.value();
    final waiting = Completer<void>();
    _waiting.add(waiting);
    return waiting.future;
  }
}
