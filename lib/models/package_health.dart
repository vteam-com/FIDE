import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/package_freshness.dart';
import 'package:fide/models/pub_outdated.dart';
import 'package:fide/models/pubspec.dart';
import 'package:fide/models/relative_time.dart';
import 'package:fide/models/semantic_version.dart';

/// How sound a dependency is, from what pub.dev tells of it: when its
/// authors last released a version and the one the project uses, the
/// Dart and Flutter SDKs that version requires, its pub points, likes,
/// downloads and publisher; scored out of [AppMetric.maxScore], as the project's quality
/// is.
class PackageHealth {
  /// Creates the health of [package], checked at [checkedAt].
  const PackageHealth({
    required this.package,
    required this.checkedAt,
    this.lastRelease,
    this.currentRelease,
    this.dartConstraint,
    this.flutterConstraint,
    this.grantedPoints,
    this.maxPoints,
    this.likes,
    this.downloads,
    this.publisher,
  });

  /// The health of [package] checked at [checkedAt], from its version
  /// [listing], as pub.dev's API serves it at `/api/packages/<name>` and
  /// pub keeps it in its cache, and its [score], served at
  /// `/api/packages/<name>/score`; either null when unknown.
  factory PackageHealth.fromJson(
    PubOutdatedPackage package, {
    required DateTime checkedAt,
    Map<String, dynamic>? listing,
    Map<String, dynamic>? score,
  }) {
    final versions = [
      for (final version in listing?[_versionsKey] as List? ?? const [])
        if (version is Map<String, dynamic>) version,
    ];
    final current = versions
        .where((version) => version[_versionKey] == package.current)
        .firstOrNull;
    final environment = current?[_pubspecKey]?[Pubspec.environmentKey];
    final tags = [
      for (final tag in score?[_tagsKey] as List? ?? const []) '$tag',
    ];
    return PackageHealth(
      package: package,
      checkedAt: checkedAt,
      lastRelease: versions
          .map(_published)
          .nonNulls
          .fold<DateTime?>(
            null,
            (last, date) => last == null || date.isAfter(last) ? date : last,
          ),
      currentRelease: current == null ? null : _published(current),
      dartConstraint: environment is Map
          ? environment[Pubspec.sdkKey] as String?
          : null,
      flutterConstraint: environment is Map
          ? environment[Pubspec.flutterKey] as String?
          : null,
      grantedPoints: score?[_grantedPointsKey] as int?,
      maxPoints: score?[_maxPointsKey] as int?,
      likes: score?[_likesKey] as int?,
      downloads: score?[_downloadsKey] as int?,
      publisher: tags
          .where((tag) => tag.startsWith(_publisherTag))
          .map((tag) => tag.substring(_publisherTag.length))
          .firstOrNull,
    );
  }

  /// JSON keys of a version listing.
  static const String _versionsKey = 'versions';
  static const String _versionKey = 'version';
  static const String _publishedKey = 'published';
  static const String _pubspecKey = 'pubspec';

  /// JSON keys of a score.
  static const String _grantedPointsKey = 'grantedPoints';
  static const String _maxPointsKey = 'maxPoints';
  static const String _likesKey = 'likeCount';
  static const String _downloadsKey = 'downloadCount30Days';
  static const String _tagsKey = 'tags';

  /// The prefix of the score tag naming the package's verified publisher.
  static const String _publisherTag = 'publisher:';

  /// The package, as `flutter pub outdated` reports it.
  final PubOutdatedPackage package;

  /// When its health was checked, which its ages count to.
  final DateTime checkedAt;

  /// When its authors last released a version, prereleases included;
  /// null when unknown.
  final DateTime? lastRelease;

  /// When the version the project uses was released; null when unknown.
  final DateTime? currentRelease;

  /// The Dart SDK constraint of the version the project uses, such as
  /// `^3.4.0`; null when unknown.
  final String? dartConstraint;

  /// The Flutter SDK constraint of the version the project uses; null
  /// when it names none, as a pure Dart package doesn't.
  final String? flutterConstraint;

  /// The pub points pub.dev granted the package; null when unknown.
  final int? grantedPoints;

  /// The most pub points a package can get; null when unknown.
  final int? maxPoints;

  /// How many users like the package on pub.dev; null when unknown.
  final int? likes;

  /// How many times the package was downloaded over the last 30 days;
  /// null when unknown.
  final int? downloads;

  /// The verified publisher of the package, such as `dart.dev`; null when
  /// it has none, or unknown.
  final String? publisher;

  /// The package's name.
  String get name => package.name;

  /// How recently its authors released a version.
  PackageFreshness get freshness => PackageFreshness.of(
    lastRelease == null ? null : checkedAt.difference(lastRelease!),
  );

  /// Whether enough is known of the package to score it: when it was
  /// last released, or that it is at risk.
  bool get isScored => lastRelease != null || package.needsAttention;

  /// The package's score out of [AppMetric.maxScore]: none for a package
  /// at risk (discontinued, or used at a version retracted or under a
  /// security advisory), else less its [freshness]'s penalty and the
  /// share of pub points it misses.
  int get score => package.needsAttention
      ? 0
      : (AppMetric.maxScore - freshness.penalty - _pointsPenalty).clamp(
          0,
          AppMetric.maxScore,
        );

  /// Package-score points the pub points it misses cost; none when
  /// unknown.
  int get _pointsPenalty {
    final granted = grantedPoints;
    final max = maxPoints;
    if (granted == null || max == null || max <= 0) return 0;
    return ((max - granted) * AppMetric.packagePointsPenaltyMax / max).round();
  }

  /// Whether the package is weak, scoring under
  /// [AppMetric.weakPackageScore], though not at risk, which is worse.
  bool get isWeak =>
      !package.needsAttention && score < AppMetric.weakPackageScore;

  /// What weakens the package, in brief, besides the reasons it needs
  /// attention ([PubOutdatedPackage.warnings]): its age when aging or
  /// stale, such as `No release in 2 years`, and its pub points when it
  /// misses some; empty when nothing does.
  List<String> get weaknesses => [
    if (freshness case PackageFreshness.aging || PackageFreshness.stale)
      PackageStrings.noReleaseInRelativeTime(
        RelativeTime.yearsIn(checkedAt.difference(lastRelease!).inDays),
      ),
    if (_pointsPenalty > 0) PackageStrings.pointsPubPoints(_points),
  ];

  /// What makes the package sound, in brief: a recent release, every pub
  /// point and a verified publisher; empty when nothing is known to.
  List<String> get strengths => [
    if (freshness == PackageFreshness.fresh)
      PackageStrings.releasedWhenValue(lastRelease!.timeAgo(checkedAt)),
    if (_pointsPenalty == 0 && grantedPoints != null)
      PackageStrings.pointsPubPoints(_points),
    if (publisher case final publisher?)
      PackageStrings.publisherPublisher(publisher),
  ];

  /// `granted/max` pub points.
  String get _points => '${grantedPoints?.localized}/${maxPoints?.localized}';

  /// The facts on the package, in brief: its likes and monthly downloads,
  /// the SDKs the version the project uses requires, such as
  /// `Dart 3.4.0+`, and that version's release when older than the last,
  /// such as `uses 1.2.0 from 8 months ago`; empty when none is known.
  List<String> get facts => [
    if (likes case final likes?) PackageStrings.compactLikes(likes.compact),
    if (downloads case final downloads?)
      PackageStrings.compactDownloadsMonth(downloads.compact),
    if (SemanticVersion.lowerBound(dartConstraint) case final dart?)
      PackageStrings.dartDart(dart),
    if (SemanticVersion.lowerBound(flutterConstraint) case final flutter?)
      PackageStrings.flutterFlutter(flutter),
    if ((package.current, currentRelease) case (final version?, final date?)
        when date != lastRelease)
      PackageStrings.usesVersionFromWhenValue(version, date.timeAgo(checkedAt)),
  ];

  /// The date [version] of a listing was published; null when unknown.
  static DateTime? _published(Map<String, dynamic> version) =>
      DateTime.tryParse('${version[_publishedKey]}');
}
