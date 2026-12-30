import 'dart:isolate';

import 'package:fcheck/fcheck.dart' as fcheck;
import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/action_outcome.dart';
import 'package:fide/models/class_split_result.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/magic_number_site.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/quality_issues.dart';
import 'package:fide/models/quick_fix.dart';
import 'package:fide/models/sdk_floor.dart';
import 'package:fide/models/source_fix.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/models/string_review.dart';
import 'package:fide/models/text_case.dart';
import 'package:fide/models/widget_state_issues.dart';
import 'package:fide/services/analyzer_fixer.dart';
import 'package:fide/services/arb_key_remover.dart';
import 'package:fide/services/arb_migrator.dart';
import 'package:fide/services/arb_translator.dart';
import 'package:fide/services/chat_model.dart';
import 'package:fide/services/class_split_writer.dart';
import 'package:fide/services/class_splitter.dart';
import 'package:fide/services/cocoa_pods_migrator.dart';
import 'package:fide/services/code_review.dart';
import 'package:fide/services/color_contrast_analyzer.dart';
import 'package:fide/services/compile_error_fixer.dart';
import 'package:fide/services/dart_fixer.dart';
import 'package:fide/services/dead_code_remover.dart';
import 'package:fide/services/dead_parameter_analyzer.dart';
import 'package:fide/services/magic_number_fixer.dart';
import 'package:fide/services/project_config_reader.dart';
import 'package:fide/services/pubspec_sorter.dart';
import 'package:fide/services/resolved_code_runner.dart';
import 'package:fide/services/source_writer.dart';
import 'package:fide/services/string_fixer.dart';
import 'package:fide/services/unused_code_finder.dart';
import 'package:path/path.dart' as p;

part 'quick_fix_handler.add_lint_rules_handler.dart';
part 'quick_fix_handler.apply_dart_fixes_handler.dart';
part 'quick_fix_handler.dart_fix_handler.dart';
part 'quick_fix_handler.fix_compile_errors_handler.dart';
part 'quick_fix_handler.fix_contrast_handler.dart';
part 'quick_fix_handler.fix_states_handler.dart';
part 'quick_fix_handler.make_number_constants_handler.dart';
part 'quick_fix_handler.migrate_to_arb_handler.dart';
part 'quick_fix_handler.quick_fix_request.dart';
part 'quick_fix_handler.raise_sdk_constraint_handler.dart';
part 'quick_fix_handler.remove_dead_packages_handler.dart';
part 'quick_fix_handler.remove_cocoa_pods_handler.dart';
part 'quick_fix_handler.remove_dead_code_handler.dart';
part 'quick_fix_handler.remove_dead_parameters_handler.dart';
part 'quick_fix_handler.remove_unused_keys_handler.dart';
part 'quick_fix_handler.sort_dependencies_handler.dart';
part 'quick_fix_handler.sort_members_handler.dart';
part 'quick_fix_handler.split_classes_handler.dart';
part 'quick_fix_handler.split_run.dart';
part 'quick_fix_handler.string_fix_handler.dart';
part 'quick_fix_handler.translate_keys_handler.dart';
part 'quick_fix_handler.upgrade_packages_handler.dart';

/// Runs one [QuickFix] on a project, from a fresh fCheck analysis; each
/// fix has its own handler, registered by fix in the runner's provider.
abstract interface class QuickFixHandler {
  /// Applies the fix as [request] asks; null when the user cancels
  /// through [QuickFixRequest.confirm].
  Future<QuickFixOutcome?> run(QuickFixRequest request);
}

/// The outcome of a fix of [request]'s project whose change to
/// pubspec.yaml ended in [outcome]: pubspec.yaml changed on success, a
/// failure thrown, anything else nothing to do; null [outcome], without a
/// project, is nothing to do.
QuickFixOutcome _pubspecOutcome(
  QuickFixRequest request,
  ActionOutcome? outcome,
) => switch (outcome) {
  null => _nothingToDo(AppStrings.noProjectIsOpen),
  ActionOutcome(tone: StatusTone.success, :final message) => (
    summary: message,
    changedFiles: [ProjectPaths(request.projectPath).pubspec],
  ),
  ActionOutcome(tone: StatusTone.error, :final message) => throw Exception(
    message,
  ),
  ActionOutcome(:final message) => _nothingToDo(message),
};

/// The outcome of a fix with nothing to do, saying so in [summary].
QuickFixOutcome _nothingToDo(String summary) =>
    (summary: summary, changedFiles: const <String>[]);

/// Applies through [fixer] the `dart fix` fixes of the codes no other
/// quick fix claims to [request]'s project, the imports they leave unused
/// removed.
Future<AnalyzerFixResult> _fixUnclaimed(
  AnalyzerFixer fixer,
  QuickFixRequest request,
) => fixer.fix(
  request.projectPath,
  select: QuickFix.unclaimedAmong,
  tidy: QuickFix.removeUnusedImports.dartCodes,
  cancel: request.cancel,
  onProgress: request.onProgress,
);
