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
  static const String title = 'Risky packages';

  /// The kind of problem the weak packages' issue names.
  static const String weakTitle = 'Weak packages';

  /// Why weak packages matter and what to do, as Markdown.
  static const String _weakGuidance =
      'A package with no release in a year may be losing its authors; '
      'after two, it is likely unmaintained, so a bug, a security flaw or '
      'a new Flutter release may find it without a fix. Few pub points '
      'tell of missing documentation, tests, platforms or analysis '
      'findings. Each package scores out of 100 in the Packages view, its '
      'review telling its strengths and weaknesses:\n\n'
      '- Look for a maintained package doing the same job, such as one '
      'its users moved to, or a fork.\n'
      '- When the package is small, consider writing what the app uses of '
      'it into the project.\n'
      '- When none of these fits, keep it, aware of the risk.';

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
            '${weak.length.count(AppStrings.packageNoun)} scoring under '
            '${AppMetric.weakPackageScore.localized}: aging or stale, and '
            'short of pub points',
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
            '${packages.length.count(AppStrings.packageNoun)} discontinued, retracted '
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
                location: SourceLocation(pubspecPath, lines[package.name] ?? 1),
                text: package.warnings.join('; '),
              ),
          ],
        );
}
