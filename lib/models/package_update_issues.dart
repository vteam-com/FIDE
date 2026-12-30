import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/pub_outdated.dart';
import 'package:fide/models/quality_issue.dart';
import 'package:fide/models/quality_issue.quality_finding.dart';
import 'package:fide/models/quick_fix.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/models/status_tone.dart';

/// The declared packages with a newer version as issues, for the AI agent
/// to tell which are outdated. No part of the project's quality, whose
/// score only the packages at risk and the weak ones lower.
extension PackageUpdateIssues on PubOutdated {
  /// The packages that can be upgraded, then those whose newer version
  /// something holds back, each at its line of the pubspec.yaml at
  /// [pubspecPath], as [lines] gives it by name, under the project folder
  /// [rootPath]; each only when there are some.
  List<QualityIssue> updateIssues(
    String rootPath, {
    required String pubspecPath,
    Map<String, int> lines = const {},
  }) {
    QualityIssue? issueOf(
      String title,
      List<PubOutdatedPackage> packages, {
      List<QuickFix> quickFixes = const [],
    }) => packages.isEmpty
        ? null
        : QualityIssue(
            label: AppStrings.countedTitle(
              title,
              packages.length.count(AppStrings.packageNoun),
            ),
            title: title,
            tone: StatusTone.info,
            rootPath: rootPath,
            quickFixes: quickFixes,
            aiVerb: null,
            findings: [
              for (final package in packages)
                QualityFinding(
                  location: SourceLocation(
                    pubspecPath,
                    lines[package.name] ?? 1,
                  ),
                  text: '${package.name} ${package.versions}',
                ),
            ],
          );
    return [
      ?issueOf(
        PackageStrings.canBeUpgraded,
        upgradable,
        quickFixes: const [QuickFix.upgradePackages],
      ),
      ?issueOf(PackageStrings.heldBack, heldBack),
    ];
  }
}
