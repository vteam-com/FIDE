part of 'dead_parameter_analyzer.dart';

/// A parameter every call of its function gives the same value, before
/// its declaration is read again: the [_FixPlanner] still drops one its
/// function never reads (fCheck's dead code finding) or one an ignore
/// comment keeps.
class _Candidate {
  _Candidate(this.callable, this.parameter, this.kind, this.sample);

  /// Its function and the calls of it.
  final _Callable callable;

  /// What every call gives it.
  final DeadParameterKind kind;

  /// The parameter.
  final FormalParameterElement parameter;

  /// One argument passing it the constant every call passes, written as
  /// the function's library can, when one can; null when never passed.
  final _Argument? sample;

  /// The parameter's name.
  String get name => parameter.name!;

  /// The candidate of [parameter] of [callable], when every call gives it
  /// the same value: none for an optional one, else one constant passed
  /// by at least [DeadParameterAnalyzer.minSameValueCalls] calls in `lib`;
  /// null otherwise.
  static _Candidate? of(_Callable callable, FormalParameterElement parameter) {
    final name = parameter.name;
    if (name == null ||
        parameter is SuperFormalParameterElement ||
        name == CodeTaxonomy.keyParameter) {
      return null;
    }
    final passed = [for (final site in callable.sites) site.argumentOf(name)];
    if (passed.every((argument) => argument == null)) {
      return parameter.isOptional
          ? _Candidate(callable, parameter, DeadParameterKind.neverPassed, null)
          : null;
    }
    if (callable.libCallCount < DeadParameterAnalyzer.minSameValueCalls) {
      return null;
    }
    final keys = {for (final argument in passed) argument?.key};
    if (keys.length != 1 || keys.first == null) return null;
    final fixable = [
      for (final argument in passed.nonNulls)
        if (argument.value?.noFix == null) argument,
    ];
    final sample =
        fixable.where((argument) => _isIn(callable, argument)).firstOrNull ??
        fixable.firstOrNull ??
        passed.first;
    return _Candidate(callable, parameter, DeadParameterKind.sameValue, sample);
  }

  /// Whether [argument], of one of [callable]'s calls, is in the file
  /// declaring it, whose names it already sees.
  static bool _isIn(_Callable callable, _Argument argument) =>
      callable.sites.any(
        (site) =>
            site.path == callable.declarationPath &&
            site.arguments.contains(argument),
      );
}
