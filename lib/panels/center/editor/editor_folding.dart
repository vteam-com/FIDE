import 'package:code_forge/code_forge.dart';
import 'package:fide/panels/center/editor/code_folding.dart';
import 'package:logging/logging.dart';

/// Whether a code editor's regions show expanded, and the status bar's
/// toggle folding or unfolding them all at once.
class EditorFolding {
  /// Creates the folding of [_code]'s regions, all expanded.
  EditorFolding(this._code);

  final CodeForgeController _code;

  final Logger _logger = Logger('EditorFolding');

  bool _regionsExpanded = true;

  /// Whether the regions show expanded, as last toggled.
  bool get regionsExpanded => _regionsExpanded;

  /// Folds every region when they show expanded, else unfolds them all;
  /// an editor offering no folding only logs it.
  void toggleAll() {
    _regionsExpanded = !_regionsExpanded;
    try {
      _code.setAllRegionsExpanded(_regionsExpanded);
    } on StateError catch (e) {
      _logger.warning('Folding unavailable: $e');
    }
    _logger.info(
      'Toggle all regions requested: '
      '${_regionsExpanded ? "expanded" : "collapsed"}',
    );
  }
}
