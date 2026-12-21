import 'package:fide/models/dart_analysis.dart';
import 'package:fide/services/dart_analyzer.dart';
import 'package:fide/services/process_runner.dart';

/// A `dart analyze` running nothing, printing for each run what [outputOf]
/// gives for its index, counting its runs.
class FakeDartAnalyzer extends DartAnalyzer {
  /// Prints what [outputOf] gives for each run, counted from 0.
  FakeDartAnalyzer(this.outputOf) : super(const ProcessRunner());

  /// Prints [output] on every run.
  FakeDartAnalyzer.printing(String output) : this((_) => output);

  /// What run after run prints, by its index.
  final String Function(int run) outputOf;

  /// How many times the project was analyzed.
  int runs = 0;

  @override
  Future<DartAnalysis> analyze(
    String projectPath, {
    Future<void>? stop,
  }) async => DartAnalysis.parse(outputOf(runs++), rootPath: projectPath);
}
