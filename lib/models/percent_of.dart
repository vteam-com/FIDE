import 'package:fide/constants/constants.dart';

/// [part] of [whole] in percent, rounded down so that only everything
/// reads as complete, as every score of a share reads (coverage, color
/// contrast, spelling); [AppMetric.percent] when [whole] is 0, as
/// nothing is then missing.
int percentOf(int part, int whole) =>
    whole == 0 ? AppMetric.percent : part * AppMetric.percent ~/ whole;
