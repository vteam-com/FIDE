import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/dead_package_report.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/package_lists.dart';
import 'package:fide/models/packages_health.dart';
import 'package:fide/models/pub_outdated.dart';

/// What the Packages tab finds, as text to share with another developer
/// or an AI agent: the dead packages and why, the packages to review with
/// their warnings and weaknesses, the weak packages, then the newer
/// versions not yet compatible; each package on a line, `- name 1.0.0 →
/// 2.0.0: what was found`, its facts joined by ` · `.
class PackagesFindings {
  /// Creates the findings of [lists], [health] and [dead] telling each
  /// package's weaknesses and why it is dead, when read.
  const PackagesFindings({required this.lists, this.health, this.dead});

  /// The packages sorted as the tab lists them.
  final PackageLists lists;

  /// The packages' health; null until read.
  final PackagesHealth? health;

  /// The dead packages' report; null until read.
  final DeadPackageReport? dead;

  /// The findings as text, a section per list holding some, headed by
  /// [title]; `All up to date` under it when nothing needs telling.
  String shareText(String title) {
    final listed = {
      for (final package in [...lists.dead, ...lists.toReview]) package.name,
    };
    final sections = [
      _section(PackageStrings.deadPackagesHeading, [
        for (final package in lists.dead)
          _line(package, [?dead?.of(package.name)?.reason]),
      ]),
      _section(PackageStrings.toReviewHeading, [
        for (final package in lists.toReview)
          _line(package, [
            if (package.canUpgrade && package.isBreaking)
              PackageStrings.breakingRelease,
            ...package.warnings,
            ...?health?.of(package.name)?.weaknesses,
          ]),
      ]),
      _section(PackageStrings.weakPackages, [
        for (final weak in health?.weak ?? const [])
          if (!listed.contains(weak.name)) _line(weak.package, weak.weaknesses),
      ]),
      _section(PackageStrings.notYetCompatibleHeading, [
        for (final package in lists.incompatible)
          _line(package, [PackageStrings.mayNotBeMutuallyCompatible]),
      ]),
    ].nonNulls;
    return [
      title,
      if (sections.isEmpty) AppStrings.allUpToDate else ...sections,
    ].join('\n\n');
  }

  /// The section [heading] with its count over [lines]; null when there
  /// is none.
  static String? _section(String heading, List<String> lines) => lines.isEmpty
      ? null
      : ['$heading (${lines.length.localized}):', ...lines].join('\n');

  /// [package]'s line: its name, its version and the one it can move to,
  /// then [facts].
  static String _line(PubOutdatedPackage package, List<String> facts) {
    final current = package.current;
    final target = package.canUpgrade
        ? package.resolvable
        : (package.hasUpdate ? package.latest : null);
    final version = switch ((current, target)) {
      (final from?, final to?) => ' $from → $to',
      (final from?, null) => ' $from',
      _ => '',
    };
    final told = facts.isEmpty
        ? ''
        : ': ${facts.join(AppStrings.factSeparator)}';
    return '- ${package.name}$version$told';
  }
}
