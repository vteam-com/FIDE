import 'package:fcheck/fcheck.dart' as fcheck;
import 'package:fide/models/action_outcome.dart';
import 'package:fide/models/constants_class.dart';
import 'package:fide/models/readable_error.dart';
import 'package:fide/models/repeated_string.dart';
import 'package:fide/providers/analyzer_fix_controller.dart';
import 'package:fide/providers/localization_controller.dart';
import 'package:fide/providers/open_documents_notifier.dart';
import 'package:fide/providers/project_overview_providers.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/services/arb_service.dart';
import 'package:fide/services/blocking_task.dart';
import 'package:fide/services/chat_model.dart';
import 'package:fide/services/string_constants_extractor.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The hardcoded strings written in several places of the open project,
/// from its latest analysis, worked out once per analysis for the Repeated
/// Strings section and its count; empty until the project is analyzed.
final repeatedStringsProvider = Provider<List<RepeatedString>>((ref) {
  final metrics = ref.watch(projectOverviewProvider).value?.code;
  return metrics == null ? const [] : RepeatedString.allIn(metrics);
});

/// The keys of each English value the open project's template ARB file
/// holds under several keys, worked out once per load of the ARB files for
/// the Repeated Strings section and the flags of the key list.
final arbRepeatsProvider = Provider.autoDispose<Map<String, List<String>>>(
  (ref) => ArbService.keysByDuplicatedEnglishValue(
    ref.watch(
      localizationControllerProvider.select((state) => state.comparisons),
    ),
  ),
);

/// Runs the Repeated Strings section's Share Strings.
final repeatedStringsControllerProvider = Provider<RepeatedStringsController>(
  (ref) => RepeatedStringsController(
    extractor: ref.read(stringConstantsExtractorProvider),
    reloadWritten: ref.read(openDocumentsProvider.notifier).reloadWritten,
  ),
);

/// Names repeated strings once as constants and refers to them in each
/// place: Share Strings.
class RepeatedStringsController {
  /// Creates a controller rewriting the strings with [_extractor] and
  /// reloading the files it wrote with [_reloadWritten].
  RepeatedStringsController({
    required this._extractor,
    required this._reloadWritten,
  });

  final StringConstantsExtractor _extractor;

  final ReloadWritten _reloadWritten;

  /// Names each of [repeated], found by [metrics] in the project at
  /// [projectPath], once as a constant and refers to it in each place: the
  /// data ids in [ConstantsClass.dataKeys], the text in
  /// [ConstantsClass.appStrings]. The outcome summarizes the rewrite, or
  /// says why nothing was; [task]'s Cancel stops it before it writes
  /// anything, and [task] is told when the strings are being rewritten.
  Future<ActionOutcome> share(
    String projectPath,
    fcheck.ProjectMetrics metrics,
    List<RepeatedString> repeated, {
    BlockingTask? task,
  }) async {
    final dataValues = {
      for (final group in repeated)
        if (group.isData) group.value,
    };
    final textValues = {
      for (final group in repeated)
        if (!group.isData) group.value,
    };
    try {
      final data = await _extractor.plan(
        projectPath,
        metrics,
        only: (string) => dataValues.contains(string.site.textParts.single),
      );
      final text = await _extractor.plan(
        projectPath,
        metrics,
        into: ConstantsClass.appStrings,
        only: (string) => textValues.contains(string.site.textParts.single),
      );
      task?.cancelToken.throwIfCancelled();
      task?.report('Rewriting the strings…');
      final rewrite = await _extractor.applyAll([
        (plan: data, selected: data.candidates),
        (plan: text, selected: text.candidates),
      ]);
      await _reloadWritten(rewrite.changedFiles);
      return rewrite.rewritten == 0
          ? ActionOutcome.info(rewrite.summary)
          : ActionOutcome.success(rewrite.summary);
    } on AiCancelledException {
      return const ActionOutcome.info(AnalyzerFixController.cancelledMessage);
    } catch (e) {
      return ActionOutcome.failure(ReadableError.describe(e));
    }
  }
}
