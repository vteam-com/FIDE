import 'package:fide/models/coverage_outline.dart';
import 'package:fide/providers/coverage_providers.dart';
import 'package:fide/providers/project_settable.dart';
import 'package:fide/providers/settable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The areas, files and steps the Coverage view has open, by key; kept
/// while its panel is hidden, none again in the next project.
final SettableProvider<Set<String>> coverageOpenProvider =
    projectSettable<Set<String>>(const {});

/// What is left to cover of the open project, or null before its coverage
/// is measured; see [CoverageOutlineNotifier].
final coverageOutlineProvider =
    NotifierProvider<CoverageOutlineNotifier, CoverageOutline?>(
      CoverageOutlineNotifier.new,
    );

/// Outlines each coverage report, keeping the user's place: while they
/// have an area open, a new report moves none of the rows, and those
/// completed stay; with none open, the furthest behind come first again.
class CoverageOutlineNotifier extends Notifier<CoverageOutline?> {
  /// The last outline, whose order the next one keeps.
  CoverageOutline? _last;

  @override
  CoverageOutline? build() {
    final report = ref.watch(coverageProvider).value;
    if (report == null || !report.hasReport) return _last = null;
    // Read, not watched: opening a row sorts nothing
    final isAtWork = ref.read(coverageOpenProvider).isNotEmpty;
    return _last = CoverageOutline.of(report, kept: isAtWork ? _last : null);
  }
}
