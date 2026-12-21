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
      'A plugin bundling a native library is never listed, even when '
      'nothing imports it: other native code may use that library, as '
      'Firebase Auth picks up the reCAPTCHA Enterprise SDK, or a package '
      'may load it through `dart:ffi`, as drift loads SQLite. A plugin '
      'listed bundles none: its native code only answers its own Dart '
      'API.\n\n'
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
          quickFixes: const [QuickFix.removeDeadPackages],
          // Removing a dependency is code's job
          aiVerb: null,
          findings: [
            for (final package in packages)
              QualityFinding(
                location: SourceLocation(pubspecPath, package.line),
                text: [
                  package.name,
                  if (package.isDev) 'dev dependency',
                  if (package.isPlugin) 'plugin bundling no native library',
                ].join(AppStrings.factSeparator),
              ),
          ],
        );
}
