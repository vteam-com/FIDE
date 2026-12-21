import 'dart:isolate';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/action_outcome.dart';
import 'package:fide/providers/action_guard.dart';
import 'package:fide/providers/open_documents_notifier.dart';
import 'package:fide/providers/package_updates_notifier.dart';
import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:fide/providers/quick_fix_providers.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/services/blocking_task.dart';
import 'package:fide/services/package_inline_planner.dart';
import 'package:fide/services/package_inliner.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether the open project is offered to inline the package of a name:
/// a weak or aging package (its health under full score) that
/// [PackageInlinePlanner.blockerOf] lets be inlined. Read when the
/// package's review opens, off the UI thread, dropped as it closes.
final packageInlineOfferedProvider = FutureProvider.autoDispose
    .family<bool, String>((ref, name) async {
      final projectPath = ref.watch(currentProjectPathProvider);
      // Only whether this package is under full score: another package's
      // health checked again changes nothing here
      final isUnderFullScore = ref.watch(
        packageHealthProvider.select(
          (health) => switch (health.value?.of(name)) {
            final health? =>
              health.isScored && health.score != AppMetric.maxScore,
            null => false,
          },
        ),
      );
      final usage = await ref.watch(packageUsageProvider(name).future);
      if (projectPath == null || usage == null || !isUnderFullScore) {
        return false;
      }
      final blocker = await Isolate.run(
        () => const PackageInlinePlanner().blockerOf(projectPath, usage),
      );
      return blocker == null;
    });

/// Runs a package review's Inline.
final packageInlineControllerProvider = Provider<PackageInlineController>(
  PackageInlineController.new,
);

/// Inlines a package into the open project: copies the code it uses into
/// `lib/third_party`, removes the package, then checks the packages
/// again.
class PackageInlineController {
  /// Creates the controller reading the services through [_ref].
  const PackageInlineController(this._ref);

  final Ref _ref;

  /// Inlines the package [name] into the open project, reporting each
  /// step to [task]; the outcome says how it went, null without a project
  /// or when cancelled before anything was written.
  Future<ActionOutcome?> inline(String name, BlockingTask task) async {
    final projectPath = _ref.read(currentProjectPathProvider);
    final writer = _ref.read(sourceWriterProvider);
    if (projectPath == null || writer == null) return null;
    final inliner = PackageInliner(
      writer,
      _ref.read(projectMaintenanceServiceProvider),
      _ref.read(classSplitWriterProvider),
      _ref.read(openDocumentsProvider.notifier).reloadWritten,
    );
    try {
      return await ActionGuard.run(
        PackageStrings.inlineName(name),
        () => inliner.inline(projectPath, name, task),
      );
    } finally {
      _ref.invalidate(deadPackagesProvider);
      _ref.read(packageUpdatesProvider.notifier).check();
    }
  }
}
