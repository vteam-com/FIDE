import 'package:fide/models/quality_issue.dart';
import 'package:fide/providers/project_overview_providers.dart';
import 'package:fide/providers/ui_state_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The quality issues found on the editor caret's line of the file at the
/// absolute path given, each holding only its findings there, as the
/// Info tab lists them.
final lineIssuesProvider = Provider.autoDispose
    .family<List<QualityIssue>, String>(
      (ref, path) => QualityIssue.allAt(
        ref.watch(qualityIssuesProvider),
        path,
        ref.watch(editorCursorLineProvider),
      ),
    );
