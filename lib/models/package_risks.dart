import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/pub_outdated.dart';
import 'package:fide/models/quality_issue.dart';
import 'package:fide/models/quality_issue.quality_finding.dart';
import 'package:fide/models/quick_fix.dart';
import 'package:fide/models/status_tone.dart';

/// The direct and dev dependencies that put the app at risk, as the
/// project's quality shows them: discontinued, so no fix comes any more,
/// security ones included, or used at a version retracted or under a
/// security advisory. Each costs quality-score points.
class PackageRisks {
  /// Creates the risks of [packages], declared in the pubspec at
  /// [pubspecPath] at [lines], by package name.
  const PackageRisks({
    required this.packages,
    required this.pubspecPath,
    this.lines = const {},
  });

  /// The risks of the packages of [report] needing attention, declared in
  /// the pubspec at [pubspecPath] at [lines].
  factory PackageRisks.of(
    PubOutdated report, {
    required String pubspecPath,
    Map<String, int> lines = const {},
  }) => PackageRisks(
    packages: [
      for (final package in report.declared)
        if (package.needsAttention) package,
    ],
    pubspecPath: pubspecPath,
    lines: lines,
  );

  /// The kind of problem the issue names.
  static const String title = 'Risky packages';

  /// Why such packages matter and what to do, as Markdown.
  static const String _guidance =
      'A discontinued package gets no more fixes, security ones included; '
      'a retracted version was withdrawn by its authors for a defect; a '
      'security advisory names a known vulnerability. Each puts the app '
      'and its users at risk:\n\n'
      '- Under an advisory or retracted: upgrade the package to a version '
      'without it.\n'
      '- Discontinued: move to the package its authors name in its place, '
      'or to another maintained one, then remove it from pubspec.yaml.\n\n'
      'Review the Packages view, from the overview\'s Packages card, to '
      'read what each newer version changes before upgrading.';

  /// The 1-based line declaring each package in the pubspec, by name.
  final Map<String, int> lines;

  /// The packages at risk, in pub's order.
  final List<PubOutdatedPackage> packages;

  /// The pubspec declaring them, by absolute path.
  final String pubspecPath;

  /// Quality-score points the packages at risk cost, capped.
  int get deduction => QualityIssue.deductionOf(
    packages.length,
    points: AppMetric.riskyPackagePoints,
    max: AppMetric.riskyPackagePointsMax,
  );

  /// The issue listing every package at risk at its line of the pubspec,
  /// listed under the project folder [rootPath]; null when none is.
  /// Upgrading fixes a version retracted or under an advisory when a
  /// newer one resolves; a discontinued package needs the user's choice
  /// of another, so the issue offers no fix for it, nor the AI.
  QualityIssue? issue(String rootPath) => packages.isEmpty
      ? null
      : QualityIssue(
          label: QualityIssue.deductionLabel(
            title,
            deduction,
            '${packages.length.count('package')} discontinued, retracted '
            'or under a security advisory',
          ),
          title: title,
          tone: StatusTone.error,
          guidance: _guidance,
          rootPath: rootPath,
          quickFixes: [
            if (packages.any((p) => p.canUpgrade && !p.isDiscontinued))
              QuickFix.upgradePackages,
          ],
          aiVerb: null,
          findings: [
            for (final package in packages)
              QualityFinding(
                path: pubspecPath,
                line: lines[package.name] ?? 1,
                text: package.warnings.join('; '),
              ),
          ],
        );
}
