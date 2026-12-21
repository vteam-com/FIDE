import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/sub_tab_view.dart';
import 'package:material_ui/material_ui.dart';

/// The views the Test tab shows, one at a time.
enum TestView implements SubTabView {
  /// The project's quality score and what `dart analyze` printed.
  quality(AppStrings.quality, Icons.verified_outlined),

  /// The test runs and their output.
  tests(AppStrings.tests, Icons.play_circle_outline),

  /// The coverage of the last full run, and the path to complete it.
  coverage(TestStrings.coverage, Icons.track_changes);

  const TestView(this.label, this.icon);

  @override
  final String label;

  @override
  final IconData icon;
}
