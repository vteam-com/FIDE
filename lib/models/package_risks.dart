import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/package_health.dart';
import 'package:fide/models/pub_outdated.dart';
import 'package:fide/models/quality_issue.dart';
import 'package:fide/models/quality_issue.quality_finding.dart';
import 'package:fide/models/quick_fix.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/models/status_tone.dart';

/// The direct and dev dependencies that weaken the app, as the project's
/// quality shows them: at risk, as discontinued, so no fix comes any
/// more, security ones included, or used at a version retracted or under
/// a security advisory; or weak, as their package score tells (stale or
/// short of pub points). Each costs quality-score points, a package at
/// risk more.
class PackageRisks {
  /// Creates the risks of [packages] and the [weak] packages, declared in
  /// the pubspec at [pubspecPath] at [lines], by package name.
  const PackageRisks({
    required this.packages,
    required this.pubspecPath,
    this.weak = const [],
    this.lines = const {},
  });

  /// The risks of the packages of [report] needing attention and the
  /// [weak] packages, declared in the pubspec at [pubspecPath] at [lines].
  factory PackageRisks.of(
    PubOutdated report, {
    required String pubspecPath,
    List<PackageHealth> weak = const [],
    Map<String, int> lines = const {},
  }) => PackageRisks(
    packages: [
      for (final package in report.declared)
        if (package.needsAttention) package,
    ],
    pubspecPath: pubspecPath,
    weak: weak,
    lines: lines,
  );

  /// The kind of problem the issue names.
  static const String title = PackageStrings.riskyPackages;

  /// The kind of problem the weak packages' issue names.
  static const String weakTitle = PackageStrings.weakPackages;

  /// Why weak packages matter and what to do, as Markdown.
  static const String _weakGuidance = PackageStrings.aPackageWithNoRelease;

  /// Why such packages matter and what to do, as Markdown.
  static const String _guidance = PackageStrings.aDiscontinuedPackageGetsNo;

  /// The 1-based line declaring each package in the pubspec, by name.
  final Map<String, int> lines;

  /// The packages at risk, in pub's order.
  final List<PubOutdatedPackage> packages;

  /// The weak packages, not at risk, in pub's order.
  final List<PackageHealth> weak;

  /// The pubspec declaring them, by absolute path.
  final String pubspecPath;

  /// Quality-score points the packages at risk and the weak ones cost,
  /// each capped.
  int get deduction => _riskDeduction + _weakDeduction;

  /// Quality-score points the packages at risk cost, capped.
  int get _riskDeduction => QualityIssue.deductionOf(
    packages.length,
    points: AppMetric.riskyPackagePoints,
    max: AppMetric.riskyPackagePointsMax,
  );

  /// Quality-score points the weak packages cost, capped.
  int get _weakDeduction => QualityIssue.deductionOf(
    weak.length,
    points: AppMetric.weakPackagePoints,
    max: AppMetric.weakPackagePointsMax,
  );

  /// The issues of the packages at risk, then of the weak ones, listed
  /// under the project folder [rootPath]; each only when it finds some.
  List<QualityIssue> issues(String rootPath) => [
    ?issue(rootPath),
    ?weakIssue(rootPath),
  ];

  /// The issue listing every weak package at its line of the pubspec,
  /// with its weaknesses, listed under the project folder [rootPath]; null
  /// when none is. Replacing a package is the user's choice: no fix, nor
  /// the AI.
  QualityIssue? weakIssue(String rootPath) => weak.isEmpty
      ? null
      : QualityIssue(
          label: QualityIssue.deductionLabel(
            weakTitle,
            _weakDeduction,
            PackageStrings.weakPackagesScoringUnder(
              weak.length.count(AppStrings.packageNoun),
              AppMetric.weakPackageScore.localized,
            ),
          ),
          title: weakTitle,
          tone: StatusTone.warning,
          guidance: _weakGuidance,
          rootPath: rootPath,
          aiVerb: null,
          findings: [
            for (final health in weak)
              QualityFinding(
                location: SourceLocation(pubspecPath, lines[health.name] ?? 1),
                text: '${health.name}: ${health.weaknesses.join(', ')}',
              ),
          ],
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
            _riskDeduction,
            PackageStrings.packagesDiscontinuedRetractedOrUnderA(
              packages.length.count(AppStrings.packageNoun),
            ),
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
                location: SourceLocation(pubspecPath, lines[package.name] ?? 1),
                text: package.warnings.join('; '),
              ),
          ],
        );
}
