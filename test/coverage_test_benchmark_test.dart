import 'dart:io';

import 'package:fide/models/coverage_gap.dart';
import 'package:fide/models/coverage_gap_kind.dart';
import 'package:fide/models/local_model.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/services/chat_model.dart';
import 'package:fide/services/code_formatter.dart';
import 'package:fide/services/coverage_analyzer.dart';
import 'package:fide/services/coverage_test_prover.dart';
import 'package:fide/services/coverage_test_writer.dart';
import 'package:fide/services/dart_analyzer.dart';
import 'package:fide/services/flutter_build_service.dart';
import 'package:fide/services/ollama_client.dart';
import 'package:fide/services/process_runner.dart';
import 'package:fide/services/project_file_walker.dart';
import 'package:fide/services/source_writer.dart';
import 'package:fide/services/test_runner.dart';
import 'package:fide/services/test_suite_inspector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import 'disk_services.dart';
import 'resolved_code_helper.dart';
import 'test_files.dart';

/// Gaps to write a test for, from `FIDE_AI_COVER`; null skips the
/// benchmark, which needs the local Ollama model and takes minutes.
final int? _gaps = int.tryParse(Platform.environment['FIDE_AI_COVER'] ?? '');

/// The project measured, from `FIDE_AI_COVER_REPO`, whose
/// `coverage/lcov.info` Run All Tests wrote; only a copy is changed.
final String _repo =
    Platform.environment['FIDE_AI_COVER_REPO'] ?? Directory.current.path;

/// Keeps the gaps whose name or file holds one of them, from
/// `FIDE_AI_COVER_ONLY`, split at commas.
final List<String> _only = (Platform.environment['FIDE_AI_COVER_ONLY'] ?? '')
    .split(',');

/// The Ollama model measured, from `FIDE_AI_MODEL`.
final String _model =
    Platform.environment['FIDE_AI_MODEL'] ?? LocalModel.defaultModel.tag;

/// What a copy of the project leaves out: built or fetched, not written.
const Set<String> _leftOut = {'.git', '.dart_tool', 'build', 'ios', 'macos'};

/// Copies the project at [from] into [to], its times kept, so the report
/// still tells the files it measured as they are.
Future<void> _copyProject(String from, String to) async {
  final result = await Process.run('rsync', [
    '-a',
    for (final name in _leftOut) '--exclude=/$name',
    '$from/',
    '$to/',
  ]);
  expect(result.exitCode, 0, reason: '${result.stderr}');
}

/// [gaps] spread evenly over their order, [count] of them.
List<CoverageGap> _spread(List<CoverageGap> gaps, int count) => [
  for (var i = 0; i < count && i < gaps.length; i++)
    gaps[i * gaps.length ~/ (count < gaps.length ? count : gaps.length)],
];

void main() {
  test(
    'the local model writes tests running the lines of coverage gaps',
    () async {
      final root = tempDir('fide_cover_bench').path;
      await _copyProject(_repo, root);
      final pubGet = await Process.run('flutter', [
        'pub',
        'get',
        '--offline',
      ], workingDirectory: root);
      expect(pubGet.exitCode, 0, reason: '${pubGet.stderr}');

      final report = const CoverageAnalyzer().analyze(root);
      final gaps = _spread([
        for (final gap in report.gaps)
          if (gap.kind == CoverageGapKind.untested &&
              _only.any('${gap.location.path} ${gap.name}'.contains))
            gap,
      ], _gaps!);
      final client = http.Client();
      addTearDown(client.close);
      final model = OllamaClient(client, preferred: _model);
      expect(await model.models.resolveModel(), startsWith(_model));
      await model.warmUp();
      const runner = ProcessRunner();
      final writer = CoverageTestWriter(
        model: model,
        prover: CoverageTestProver(
          writer: SourceWriter(
            resolvedCodeOf(root),
            const CodeFormatter(runner),
            runner,
            () async => p.join(testDartSdkPath, 'bin', 'dart'),
          ),
          analyzer: const DartAnalyzer(runner),
          tests: const TestRunner(
            FlutterBuildService(runner),
            TestSuiteInspector(ProjectFileWalker()),
          ),
          files: diskReader,
        ),
        operatingSystem: Platform.operatingSystem,
      );
      var proven = 0;
      final total = Stopwatch()..start();
      for (final gap in gaps) {
        final steps = <String>[];
        final watch = Stopwatch()..start();
        final test = await writer.write(
          root,
          gap,
          report.fileAt(gap.location.path)!,
          onStep: (step) => steps.add('${watch.elapsed.inSeconds} s $step'),
          cancel: AiCancelToken(),
        );
        if (test.path != null) proven++;
        print(
          '  ${ProjectPaths(root).relativeOf(gap.location.path)} ${gap.name} '
          '${gap.ranges}: ${test.linesRun}/${test.linesAsked} lines, '
          '${watch.elapsed.inSeconds} s, ${steps.length} steps — '
          '${test.summary.split('\n').take(12).join('\n    ')}',
        );
        if (Platform.environment['FIDE_AI_COVER_SHOW'] != null) {
          print(steps.join('\n'));
          print(test.content);
        }
      }
      print(
        '  BENCH ${model.name} coverageTest: $proven/${gaps.length} proven, '
        '${total.elapsed.inSeconds} s',
      );
    },
    skip: _gaps == null
        ? 'set FIDE_AI_COVER to the gaps to test with the local Ollama '
              'model, FIDE_AI_COVER_REPO to the project'
        : null,
    timeout: Timeout.none,
  );
}
