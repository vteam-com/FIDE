import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/output_severity.dart';

/// Which entries of command output a console shows.
enum OutputFilter {
  /// Every line.
  all(RunStrings.allOutput),

  /// The errors, each with the lines continuing it.
  errors(RunStrings.errors, OutputSeverity.error),

  /// The warnings, each with the lines continuing it.
  warnings(RunStrings.warnings, OutputSeverity.warning);

  const OutputFilter(this.label, [this.severity]);

  /// The filter's name, as its button's tooltip shows it.
  final String label;

  /// The severity of the entries shown; null for every line.
  final OutputSeverity? severity;
}
