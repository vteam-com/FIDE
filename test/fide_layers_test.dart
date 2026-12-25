import 'dart:io';

import 'package:fcheck/fcheck.dart';
import 'package:fide/services/parsed_source_file.dart';
import 'package:flutter_test/flutter_test.dart';

/// The name `// ignore:` comments give fCheck's layers analyzer: a file
/// starting with one is left out of the layers check.
const String _layersIgnoreName = 'fcheck_layers';

/// FIDE's own layers, checked by `tool/check.sh`'s Layers step, the test
/// suite and CI alike: fCheck's layers analyzer stays on, no file skips
/// it, and no import goes against the layers. `fcheck --strict` alone
/// can't tell, as `.fcheck` may turn one analyzer off and files may skip
/// one at no cost to the score.
void main() {
  final config = FcheckConfig.loadForInputDirectory(Directory.current);

  test('.fcheck keeps the layers analyzer on', () {
    expect(config.effectiveEnabledAnalyzers, contains(AnalyzerDomain.layers));
  });

  test('no import goes against the layers', () {
    final metrics = AnalyzeFolder(
      config.analysisDirectory,
      excludePatterns: config.mergeExcludePatterns(const []),
      enabledAnalyzers: const {AnalyzerDomain.layers},
    ).analyze();

    expect(metrics.layersAnalyzerEnabled, isTrue);
    expect(metrics.layersEdgeCount, isPositive);
    expect(metrics.layersIssues.map((issue) => '$issue'), isEmpty);
  });

  test('no file skips the layers check', () {
    final skipping = [
      for (final file in ParsedSourceFile.readAll(
        config.analysisDirectory.path,
        ignoreName: _layersIgnoreName,
      ))
        if (file.isIgnored) file.path,
    ];

    expect(skipping, isEmpty);
  });
}
