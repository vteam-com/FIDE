import 'package:fide/models/quality_baseline.dart';
import 'package:fide/providers/open_documents_notifier.dart';
import 'package:fide/providers/project_overview_providers.dart';
import 'package:fide/providers/provider_read.dart';

/// The open project's quality as it is now, read with [read] before a
/// task changes the project's files; never starting its analyses, so
/// without a score when nothing showed it yet.
QualityBaseline readQualityBaseline(ProviderRead read) => QualityBaseline(
  score: read(projectQualityProvider.exists)
      ? read(projectQualityProvider)?.score
      : null,
  savedRevision: read(savedFilesRevisionProvider),
);
