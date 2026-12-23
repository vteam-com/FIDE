import 'package:fide/constants/core_constants.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/file_layout_review_provider.dart';
import 'package:fide/providers/git_repo_controller.dart';
import 'package:fide/providers/package_updates_notifier.dart';
import 'package:fide/providers/repeated_settings_review_provider.dart';
import 'package:fide/providers/view_dialog_review_provider.dart';
import 'package:fide/services/idle_gate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

/// The gate holding background work back while the user interacts,
/// touched by every key, click and pointer move (`UserActivityListener`);
/// kept for the app's life.
final userIdleProvider = Provider<IdleGate>((ref) {
  final gate = IdleGate(AppDuration.interactionPause);
  ref.onDispose(gate.dispose);
  return gate;
});

/// Starts, once the user's interaction pauses after a project opens, the
/// work every side panel tab's badge counts, so each badge tells the
/// project's state without its tab being opened first: the repository's
/// state (Git), the project's quality (Test), the overview and the
/// spelling check (Strings), the packages' check (Packages) and the
/// Analyzer tab's reviews.
///
/// The badges themselves only follow that work (`follow`), never starting
/// it; once started, each source runs again by itself as saves pause,
/// through the analyses' shared queue, off the UI thread. Listened to by
/// the main layout; a project switch drops a start still waiting.
final badgeSourcesProvider = Provider<void>((ref) {
  final projectPath = ref.watch(currentProjectPathProvider);
  if (projectPath == null) return;
  final sources = <ProviderBase<Object?>>[
    // Cheapest first: `git status` answers at once
    gitRepoControllerProvider(projectPath),
    projectOverviewProvider,
    projectQualityProvider,
    spellingProvider,
    packageUpdatesProvider,
    fileLayoutReviewProvider,
    repeatedSettingsReviewProvider,
    viewDialogReviewProvider,
  ];
  final drop = ref.watch(userIdleProvider).whenIdle(() {
    for (final source in sources) {
      ref.read(source);
    }
  });
  ref.onDispose(drop);
});
