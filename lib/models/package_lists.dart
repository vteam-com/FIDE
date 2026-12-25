import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/pub_outdated.dart';
import 'package:fide/models/status_tone.dart';

/// The open project's declared pub.dev packages sorted into the Packages
/// tab's lists, the one sorting its badge, its card, its lists and the
/// overview's Packages row all count, so they never disagree: the dead
/// ones, nothing of the project using them, listed there alone, as
/// removing a package beats reviewing it; those to review; those whose
/// newer version something holds back; then those up to date. The packages not on pub.dev, such as the Flutter SDK's, are
/// left out.
class PackageLists {
  /// Creates the lists, each in pub's order.
  const PackageLists({
    required this.dead,
    required this.toReview,
    required this.heldBack,
    required this.upToDate,
  });

  /// Sorts [report]'s declared packages, those [isHosted] tells are on
  /// pub.dev, into the lists, [isDead] telling the dead ones.
  factory PackageLists.of(
    PubOutdated report, {
    required bool Function(String name) isHosted,
    required bool Function(String name) isDead,
  }) {
    bool isLive(PubOutdatedPackage package) =>
        isHosted(package.name) && !isDead(package.name);
    final dead = [
      for (final package in report.declared)
        if (isDead(package.name)) package,
    ];
    final toReview = report.toReview.where(isLive).toList();
    final heldBack = report.heldBack.where(isLive).toList();
    final listed = {
      for (final package in [...dead, ...toReview, ...heldBack]) package.name,
    };
    return PackageLists(
      dead: dead,
      toReview: toReview,
      heldBack: heldBack,
      upToDate: [
        for (final package in report.declared)
          if (isHosted(package.name) && !listed.contains(package.name)) package,
      ],
    );
  }

  /// The packages nothing of the project uses.
  final List<PubOutdatedPackage> dead;

  /// The packages the user can act on: those needing attention first,
  /// then those that can be upgraded.
  final List<PubOutdatedPackage> toReview;

  /// The packages whose newer version something holds back: nothing to
  /// act on until it moves, unless the user overrides it.
  final List<PubOutdatedPackage> heldBack;

  /// The packages no other list holds.
  final List<PubOutdatedPackage> upToDate;

  /// Whether a package to review needs attention: a security advisory, a
  /// retracted version or a discontinued package.
  bool get isUrgent => toReview.any((package) => package.needsAttention);

  /// How many packages the user can act on now, the Packages tab's badge:
  /// the dead ones to remove and those to review, each counted once.
  int get actionable => dead.length + toReview.length;

  /// The tone of the packages to review, as the card and the overview
  /// show it: the error one when one [isUrgent], the warning one while
  /// some are to review, success with none.
  StatusTone get reviewTone => toReview.isEmpty
      ? StatusTone.success
      : isUrgent
      ? StatusTone.error
      : StatusTone.warning;

  /// What the card and the overview tell of the packages to review: how
  /// many, or all up to date.
  String get reviewFact => toReview.isEmpty
      ? AppStrings.allUpToDate
      : AppStrings.packagesToReview(
          toReview.length.count(AppStrings.packageNoun),
        );
}
