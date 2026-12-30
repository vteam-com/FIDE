import 'dart:io';

import 'package:fcheck/fcheck.dart' as fcheck;
import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/action_outcome.dart';
import 'package:fide/models/app_icon_review.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/readable_error.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/providers/settable.dart';
import 'package:fide/services/app_icon_fixer.dart';
import 'package:fide/services/blocking_task.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';
import 'package:path/path.dart' as p;

/// Logs the icons that could not be written.
final Logger _logger = Logger('AppIconFixController');

/// The App Icons view's fixes, with the ids of the platforms whose icons
/// are being written.
final appIconFixControllerProvider =
    NotifierProvider.autoDispose<AppIconFixController, Set<String>>(
      AppIconFixController.new,
    );

/// Regenerates platforms' app icons from a master image, one platform at
/// a time; its state is the ids of the platforms being written, and
/// [masterId] while the master itself is.
class AppIconFixController extends Notifier<Set<String>> {
  /// The state's entry while the master image is being rewritten.
  static const String masterId = 'master';

  /// Writes the icons.
  late AppIconFixer _fixer;

  /// Reloads the files a fix rewrote in the editor.
  late ReloadWritten _reloadWritten;

  /// Switches to a rewritten master image.
  late Settable<String?> _masterChoice;

  /// Starts with no platform being written.
  @override
  Set<String> build() {
    _fixer = ref.watch(appIconFixerProvider);
    _reloadWritten = ref.watch(openDocumentsProvider.notifier).reloadWritten;
    _masterChoice = ref.watch(appIconMasterChoiceProvider.notifier);
    return const {};
  }

  /// Writes the icons of [platforms] in the project at [projectPath] from
  /// the image at [masterPath], first rewriting that image as a square
  /// PNG large enough when [fixMaster], then drops the cached previews
  /// and reloads the files rewritten in the editor; the outcome counts
  /// the files written, or lists what failed. [task], when given, is told
  /// each step, and its Cancel stops before the next platform.
  Future<ActionOutcome> fix(
    String projectPath,
    Iterable<AppIconPlatformReview> platforms,
    String masterPath, {
    bool fixMaster = false,
    BlockingTask? task,
  }) async {
    _update({
      ...state,
      if (fixMaster) masterId,
      for (final platform in platforms) platform.id,
    });
    // Absolute paths: the master may live outside the project
    final written = <String>[];
    final failures = <String>[];
    var source = masterPath;
    if (fixMaster) {
      task?.report(QualityStrings.rewritingTheMasterImage);
      await _attempt(failures, QualityStrings.masterImageError, () async {
        source = await _fixer.fixMaster(masterPath);
        written.add(source);
        _masterChoice.set(source);
      });
      _update({...state}..remove(masterId));
    }
    for (final platform in platforms) {
      if (task?.isCancelled ?? false) break;
      task?.report(QualityStrings.writingThePlatformLabelIcons(platform.label));
      await _attempt(
        failures,
        (error) => '${platform.label}: $error',
        () async {
          final files = await _fixer.fix(
            projectPath,
            fcheck.AppIconPlatform.values.byName(platform.id),
            source,
          );
          written.addAll([for (final path in files) p.join(projectPath, path)]);
        },
      );
      _update({...state}..remove(platform.id));
    }
    // The previews show files rewritten in place
    PaintingBinding.instance.imageCache
      ..clear()
      ..clearLiveImages();
    await _reloadWritten(written);
    return failures.isEmpty
        ? ActionOutcome.success(
            QualityStrings.wroteFiles(
              written.length.count(AppStrings.fileNoun),
            ),
          )
        : ActionOutcome.failure(failures.join('\n'));
  }

  /// Runs [write], adding why it failed to [failures], worded by
  /// [failureOf], when the icons can't be made or written.
  static Future<void> _attempt(
    List<String> failures,
    String Function(String error) failureOf,
    Future<void> Function() write,
  ) async {
    try {
      await write();
    } on AppIconFixException catch (e) {
      failures.add(failureOf(ReadableError.describe(e)));
    } on IOException catch (e) {
      _logger.warning('Icons not written: ${failureOf('$e')}');
      failures.add(failureOf(ReadableError.describe(e)));
    }
  }

  /// Replaces the state with [fixing], unless the controller was disposed
  /// while a fix was pending.
  void _update(Set<String> fixing) {
    if (ref.mounted) state = fixing;
  }
}
