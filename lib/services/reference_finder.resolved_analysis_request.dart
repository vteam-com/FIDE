part of 'reference_finder.dart';

/// Asks for the result of [analysis] over the project's code resolved;
/// see [ReferenceFinder.runResolved].
class ResolvedAnalysisRequest<T> extends ReferenceRequest<T> {
  /// Creates the request running [analysis].
  const ResolvedAnalysisRequest(this.analysis);

  /// The analysis to run in the worker.
  final ResolvedAnalysis<T> analysis;

  /// [analysis]'s result over [units].
  Future<T> runOn(ResolvedUnits units) async => analysis(units);
}
