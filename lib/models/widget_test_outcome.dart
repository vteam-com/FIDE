import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/locale_number.dart';

/// What Write Widget Tests did: the test files it wrote, the widgets they
/// test, the widgets it couldn't build and the files whose tests didn't
/// compile.
class WidgetTestOutcome {
  /// The files whose tests didn't compile, each with why.
  final List<String> failed = [];

  /// The widgets no sample could build, each with the type it lacked.
  final List<String> skipped = [];

  /// The widgets the written tests pump.
  int widgets = 0;

  /// The test files written.
  final List<String> written = [];

  /// One line for the user.
  String get summary => [
    if (written.isNotEmpty)
      TestStrings.wroteTestsForWidgetsInFiles(
        widgets.count(AppStrings.widgetNoun),
        written.length.count(AppStrings.fileNoun),
      ),
    if (skipped.isNotEmpty) TestStrings.skippedSkipped(skipped.join(', ')),
    if (failed.isNotEmpty) TestStrings.didntCompileFailed(failed.join('; ')),
  ].join(' ');
}
