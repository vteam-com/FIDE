import 'package:fide/models/app_icon_review.dart';
import 'package:fide/providers/app_providers.dart';

/// What the App Icons view shows for the open project, checked again
/// once saves of files other than Dart source pause (a code edit can't
/// change an icon), one check at a time, and when another master image
/// is picked; null without a project.
final appIconReviewProvider = projectAnalysisProvider<AppIconReview>((
  ref,
  projectPath,
) {
  final masterPath = ref.watch(appIconMasterProvider.future);
  final inspector = ref.watch(appIconInspectorProvider);
  return () async =>
      inspector.review(projectPath, masterPath: await masterPath);
}, revision: savedAssetsRevisionProvider);
