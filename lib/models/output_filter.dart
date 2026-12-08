import 'package:fide/models/output_severity.dart';

/// Which entries of command output a console shows.
enum OutputFilter {
  /// Every line.
  all('All Output'),

  /// The errors, each with the lines continuing it.
  errors('Errors', OutputSeverity.error),

  /// The warnings, each with the lines continuing it.
  warnings('Warnings', OutputSeverity.warning);

  const OutputFilter(this.label, [this.severity]);

  /// The filter's name, as its button's tooltip shows it.
  final String label;

  /// The severity of the entries shown; null for every line.
  final OutputSeverity? severity;
}
