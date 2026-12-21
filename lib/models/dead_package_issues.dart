import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/dead_package_report.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/quality_issue.dart';
import 'package:fide/models/quality_issue.quality_finding.dart';
import 'package:fide/models/quick_fix.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/models/status_tone.dart';

/// The dead package analyzer's report as the project's quality shows it:
/// one issue listing every package nothing uses, at its line of
/// pubspec.yaml. It costs no quality-score points while the analysis is
/// under evaluation.
extension DeadPackageIssues on DeadPackageReport {
  /// The kind of problem the issue names.
  static const String title = PackageStrings.deadPackagesHeading;

  /// Why dead packages matter and what to do, as Markdown.
  static const String _guidance = PackageStrings.aPackageNothingImportsStill;

  /// The issue listing every dead package at its line of the pubspec,
  /// listed under the project folder [rootPath]; null when there is none.
  QualityIssue? issue(String rootPath) => packages.isEmpty
      ? null
      : QualityIssue(
          label: PackageStrings.titlePackagesNothingImports(
            title,
            packages.length.count(AppStrings.packageNoun),
          ),
          title: title,
          tone: StatusTone.warning,
          guidance: _guidance,
          rootPath: rootPath,
          quickFixes: const [QuickFix.removeDeadPackages],
          // Removing a dependency is code's job
          aiVerb: null,
          findings: [
            for (final package in packages)
              QualityFinding(
                location: SourceLocation(pubspecPath, package.line),
                text: [
                  package.name,
                  if (package.isDev) PackageStrings.devDependency,
                  if (package.isPlugin)
                    PackageStrings.pluginBundlingNoNativeLibrary,
                ].join(AppStrings.factSeparator),
              ),
          ],
        );
}
