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
  static const String title = 'Dead packages';

  /// Why dead packages matter and what to do, as Markdown.
  static const String _guidance =
      'A package nothing imports still costs: `pub get` downloads it and '
      'its dependencies, it narrows the versions pub can pick for the '
      'others, and its advisories and discontinuation are the app\'s to '
      'review. Remove it from pubspec.yaml.\n\n'
      'A plugin may be there for its native code alone, as '
      '`sqlite3_flutter_libs` bundles SQLite: Remove Dead Packages leaves '
      'plugins alone, so remove one by hand when the app doesn\'t need '
      'it.\n\n'
      'End a dependency\'s line of pubspec.yaml with '
      '`# ignore: fcheck_dead_package` to keep it.';

  /// The issue listing every dead package at its line of the pubspec,
  /// listed under the project folder [rootPath]; null when there is none.
  QualityIssue? issue(String rootPath) => packages.isEmpty
      ? null
      : QualityIssue(
          label:
              '$title: ${packages.length.count(AppStrings.packageNoun)} '
              'nothing imports',
          title: title,
          tone: StatusTone.warning,
          guidance: _guidance,
          rootPath: rootPath,
          quickFixes: [if (removable.isNotEmpty) QuickFix.removeDeadPackages],
          // Removing a dependency is code's job; keeping a plugin the
          // user's call
          aiVerb: null,
          findings: [
            for (final package in packages)
              QualityFinding(
                location: SourceLocation(pubspecPath, package.line),
                text: [
                  package.name,
                  if (package.isDev) 'dev dependency',
                  if (package.isPlugin) 'plugin: may be needed natively',
                ].join(AppStrings.factSeparator),
              ),
          ],
        );
}
