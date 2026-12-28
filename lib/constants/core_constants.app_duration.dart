part of 'core_constants.dart';

/// Common animation and timing durations used by UI interactions.
class AppDuration {
  /// How long a section takes to expand or collapse.
  static const Duration expand = Duration(milliseconds: 200);

  static const Duration editorScroll = Duration(milliseconds: 100);

  /// How long the workspace gradient takes to glide to the active panel.
  static const Duration gradientMove = Duration(milliseconds: 300);

  /// How long the active panel's outline takes to fade in or out as the
  /// focus moves, as long as the gradient takes to glide there.
  static const Duration activeOutline = gradientMove;
  static const Duration tooltipWait = Duration(seconds: 1);
  static const Duration messageAnimation = Duration(milliseconds: 300);
  static const Duration messageSuccess = Duration(seconds: 4);
  static const Duration messageWarning = Duration(seconds: 6);
  static const Duration messageError = Duration(seconds: 8);

  /// How long an information message bar stays, as long as a success's.
  static const Duration messageInfo = messageSuccess;
  static const Duration buildStatusResetDelay = Duration(seconds: 5);
  static const Duration aiSuggestionTimeout = Duration(seconds: 30);
  static const Duration aiGenerateTimeout = Duration(seconds: 60);
  static const Duration aiToolStepTimeout = Duration(seconds: 180);
  static const Duration aiReviewTimeout = Duration(seconds: 300);

  /// How long the run of one test the AI wrote may take, building it
  /// included, before it is stopped as never ending.
  static const Duration coverageTestLimit = Duration(minutes: 3);

  /// How long a test may run against changed code, which may never end,
  /// before the change is told nothing about.
  static const Duration coverageMutationLimit = Duration(seconds: 30);

  /// How long writing a coverage gap's test may take before no other
  /// attempt starts: longer costs the user more than the gap is worth.
  static const Duration coverageTestBudget = Duration(minutes: 2);
  static const Duration aiModelKeepAlive = Duration(minutes: 30);

  /// How long a started Ollama server is given to answer.
  static const Duration ollamaStartupTimeout = Duration(seconds: 20);

  /// How long Ollama's server is given to answer whether it runs, as it
  /// answers at once on this computer when it does.
  static const Duration ollamaProbeTimeout = Duration(seconds: 2);

  /// How often a starting Ollama server is asked whether it answers.
  static const Duration ollamaStartupPoll = Duration(milliseconds: 500);
  static const Duration projectCreateTimeout = Duration(seconds: 60);
  static const Duration aiProjectCreateTimeout = Duration(seconds: 120);
  static const Duration gitOperationTimeout = Duration(seconds: 30);
  static const Duration loginShellTimeout = Duration(seconds: 30);

  /// How long a request to pub.dev for a package's changelog may take.
  static const Duration packageDownloadTimeout = Duration(seconds: 30);

  /// How often a running FIDE asks GitHub whether a newer release is out,
  /// well within GitHub's limit on unauthenticated requests.
  static const Duration updateCheckInterval = Duration(hours: 4);

  /// How long after the login shell's `PATH` failed to read it is read
  /// again, in the background.
  static const Duration loginShellRetryInterval = Duration(minutes: 1);

  /// How long a burst of edits or file system events must pause before
  /// the views depending on them update.
  static const Duration updateDebounce = Duration(milliseconds: 150);

  /// How long saves and file changes must pause, as when the AI agent
  /// writes file after file, before the project's quality is analyzed and
  /// Git reads the repository again: longer than [updateDebounce], so a
  /// save and the tree update it causes read it once.
  static const Duration saveBurstPause = Duration(milliseconds: 500);

  /// How long the user's keys, clicks and pointer moves must pause before
  /// the work a side panel tab's badge counts starts in the background,
  /// so it never competes with the UI while the user works.
  static const Duration interactionPause = Duration(seconds: 1);

  /// How long a task's outcome waits for the project's quality to be
  /// analyzed again after the task's saves, before it takes the score as
  /// it is: a few times [saveBurstPause], after which the analyses have
  /// started if they run at all.
  static const Duration qualityRecheckWait = Duration(seconds: 2);

  /// Longest new output waits before it is shown, a command's lines or
  /// the words of an AI reply, so a burst updates the view a few times,
  /// not once per line or word.
  static const Duration outputLogPublish = Duration(milliseconds: 50);

  /// How often the time a running panel action has run ticks.
  static const Duration elapsedTick = Duration(seconds: 1);

  /// Longest the Dart language server may take to start, Dart SDK lookup
  /// included, before the editor opens without it; it starts in well
  /// under a second.
  static const Duration languageServerStart = Duration(seconds: 10);

  /// Least time the Dart language server must have run for it to start
  /// again once it stops by itself: one stopping sooner would only stop
  /// again.
  static const Duration languageServerMinUptime = Duration(minutes: 1);

  /// How long CodeForge takes to open a file in the Dart language server:
  /// it waits 300 ms after showing it the file, dropping the edits made
  /// meanwhile, plus a margin.
  static const Duration languageServerOpen = Duration(milliseconds: 400);

  /// Pause in edits after which CodeForge has sent the language server the
  /// edits it queued: its 200 ms debounce, plus a margin.
  static const Duration languageServerSyncPause = Duration(milliseconds: 300);

  /// Longest the project's quality waits for the Dart language server to
  /// analyze what changed, before `dart analyze` runs instead: far longer
  /// than it takes after a save, as a server never done is stuck.
  static const Duration languageServerSettle = Duration(seconds: 30);

  /// The time a frame has to be drawn in on a 60 Hz display.
  static const Duration frameBudget = Duration(microseconds: 16667);

  /// Least time between two updates of the Performance pane while it
  /// records, as an app draws up to 120 frames a second.
  static const Duration performancePublish = Duration(milliseconds: 250);

  /// Pause after the app debugged changes (a hot reload, a route pushed)
  /// before the widget inspector reads its tree again, so the app has
  /// drawn its new frame and a burst of changes reads it once.
  static const Duration inspectorSettle = Duration(milliseconds: 300);

  const AppDuration._();
}
