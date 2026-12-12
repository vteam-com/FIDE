import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/relative_time.dart';

/// What the recent projects menu tells of a project under its name: its
/// version and when its files last changed.
class RecentProjectFacts {
  /// Creates the facts of a project, each null when unknown.
  const RecentProjectFacts({this.versionLabel, this.lastModified});

  /// Nothing known.
  static const RecentProjectFacts unknown = RecentProjectFacts();

  /// When a file of the project last changed on disk; null when it has
  /// none or they can't be read.
  final DateTime? lastModified;

  /// The version as shown (`v1.2.0+3`); null without one.
  final String? versionLabel;

  /// The facts on one line (`v1.2.0+3 · 2 days ago`), measured against
  /// [now] (the current time when omitted); null when none is known.
  String? summary([DateTime? now]) {
    final facts = [?versionLabel, ?lastModified?.timeAgo(now)];
    return facts.isEmpty ? null : facts.join(AppStrings.factSeparator);
  }

  /// These facts with [versionLabel] in place of the one read, such as
  /// the open project's, which follows its edits.
  RecentProjectFacts withVersion(String? versionLabel) => RecentProjectFacts(
    versionLabel: versionLabel,
    lastModified: lastModified,
  );
}
