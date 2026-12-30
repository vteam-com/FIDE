part of 'core_constants.dart';

/// Miscellaneous integer thresholds, limits, and scale factors used across the app.
class AppMetric {
  static const int terminalMaxLines = 1000;
  static const int colorChannelMax = 255;
  static const int fileSizeDivisor = 1024;

  /// Bytes in a megabyte, each unit [fileSizeDivisor] times the previous.
  static const int bytesPerMegabyte = fileSizeDivisor * fileSizeDivisor;

  /// Most project-wide analyses running at once (`AnalysisQueue`): a save
  /// reruns about ten, each in an isolate of its own, which would leave
  /// the editor and the local AI model no CPU; the others wait their turn.
  static const int analysisRunsMax = 2;

  /// Most recent projects kept, listed in the title bar's project menu
  /// and on the welcome screen.
  static const int mruFolderLimit = 20;

  /// Most files a project's Recent Files list keeps, in the Info tab
  /// while nothing is selected.
  static const int recentFilesLimit = 8;

  /// Highest count a `CountBadge` shows in full; past it, it reads
  /// `99+`, so a large count can't spread over the next tab.
  static const int badgeMaxCount = 99;

  /// Most matches a project search lists; past it they are only counted,
  /// so a common word can't fill the Search tab with tens of thousands of
  /// rows.
  static const int projectSearchMaxResults = 2000;
  static const int aiContextPreviewChars = 2000;

  /// Most steps the agent takes for an edit: a local model edits in small
  /// steps, and a loop stops well before, after [aiMaxRepeatedCalls].
  static const int aiMaxToolRounds = 50;

  /// Lines shown around an edit in what `replace_in_file` answers.
  static const int aiEditContextLines = 3;

  /// Most characters of the lines `replace_in_file` shows when it can't
  /// replace, where the text, or its first line, is.
  static const int aiEditHintChars = 3000;

  /// Calls the agent repeats, with nothing changed in between, before it
  /// stops: a local model can loop on one, such as `check_build`.
  static const int aiMaxRepeatedCalls = 3;

  /// Most steps the agent takes to answer a question, reading the code it
  /// needs: fewer than an edit, which also writes and checks.
  static const int aiMaxAnswerRounds = 12;
  static const int aiChatHistoryMessages = 6;

  /// Most characters of earlier chat messages sent with a new request,
  /// the latest kept first, so a long reply doesn't fill the local model's
  /// context before the agent starts.
  static const int aiHistoryChars = 12000;

  /// Most paths the agent's `list_files` returns: enough to find a file,
  /// few enough to cost the local model little to read.
  static const int aiMaxListedFiles = 200;

  /// Most characters one `read_file` returns, cut at a line end; the
  /// agent reads on from a later line. A whole large file would cost a
  /// local model tens of seconds to read, again on every later step.
  static const int aiReadFileChars = 16000;

  /// Most characters of build or analyzer errors the agent is sent: the
  /// first errors, which the others often follow from.
  static const int aiBuildErrorChars = 8000;

  /// Most characters of a command's output the agent's `run_command`
  /// returns: its end, which says how the command went.
  static const int aiCommandOutputChars = 4000;

  /// Most changed files the agent's `run_command` names.
  static const int aiMaxChangedFilesListed = 20;

  /// Most lines the agent's `search` returns.
  static const int aiSearchMaxResults = 50;

  /// Most places of one name the agent's `package_usage` lists, or of one
  /// finding its `project_findings` does, the others counted: enough to
  /// show where, few enough for a name used hundreds of times.
  static const int aiPackageUsagePlaces = 3;

  /// Most declarations the agent's `project_declarations` lists in each
  /// of its rankings, the others counted.
  static const int aiDeclarationsListed = 10;

  /// Most characters of a line the agent's `search` shows: a minified
  /// script's line runs to hundreds of thousands.
  static const int aiSearchLineChars = 200;

  /// Most uses the agent's `find_references` lists, the others counted.
  static const int aiReferencesListed = 30;

  /// Most findings the agent's `diagnostics` lists, errors first, the
  /// others counted.
  static const int aiDiagnosticsListed = 40;

  /// Most findings of one kind the agent's `project_findings` lists, the
  /// others counted.
  static const int aiFindingsListed = 40;

  /// Most findings of each issue the agent's `project_findings` lists when
  /// asked for every kind: enough to show what the issue is.
  static const int aiFindingsSampled = 3;

  /// Most files the question removing a platform names among those Git
  /// has no copy of, the others counted.
  static const int lostFilesListed = 8;

  /// Most characters the agent's `project_findings` returns.
  static const int aiFindingsChars = 8000;

  /// Most characters of what changed since the last commit the agent's
  /// `git_changes` returns: the files changed, then their diff, cut.
  static const int aiGitChangesChars = 6000;

  /// Characters of the changes since the last commit Fix Build sends with
  /// the errors, the local model reading them in about a second.
  static const int aiBuildDiffChars = 4000;

  /// Most commits the agent's `git_changes` lists, the latest first.
  static const int aiGitCommitsListed = 5;

  /// Most lines a prompt's quote of the code (`lib/a.dart:12-30`) sends
  /// the model, from its first line: a quote is meant to be read whole,
  /// a file to be outlined first.
  static const int aiQuotedLinesMax = 200;

  /// Most quotes of the code (`lib/a.dart:12-30`) a prompt sends the
  /// model the lines of.
  static const int aiQuotesMax = 3;

  /// Most characters of the staged changes the commit message writer
  /// reads, as a digest of the whole change.
  static const int aiCommitDiffChars = 12000;

  /// Most recent commit messages the commit message writer is shown as
  /// the project's style.
  static const int aiCommitStyleExamples = 5;

  /// Most characters of those recent commit messages.
  static const int aiCommitStyleChars = 1500;

  static const int aiReviewContextChars = 40000;

  /// Context window of every model request, in tokens: room for Fix
  /// Build's file reads and history. Ollama otherwise gives a model its
  /// full context, whose memory can spill onto the CPU and slow it many
  /// times over, and reloads the model whenever the size changes.
  static const int aiContextTokens = 32768;

  /// Longest reply of a request answering a question, in tokens, about
  /// 30 s of writing on MiMo: room for an explanation with code, while a
  /// model looping on one line stops instead of running until the
  /// request times out, as MiMo did, listing "may not properly handle
  /// edge cases" 294 times in 180 s.
  static const int aiAnswerMaxTokens = 2048;

  /// Longest reply of a request editing files or fixing a build, in
  /// tokens: room for a whole file written with write_file, about 5 minutes
  /// of writing on MiMo. Without a cap, a model that loops writes the same
  /// text until stopped by hand, as it did in the AI panel.
  static const int aiEditMaxTokens = 16384;

  /// Longest reply writing a coverage gap's test, in tokens: room for a
  /// few tests and their fakes, not for a model rambling on.
  static const int aiCoverageTestMaxTokens = 2048;

  /// Most characters of a failed run sent back with a coverage gap's test.
  static const int aiCoverageFailureChars = 4000;

  /// Most other gaps of a short file a coverage gap's test is also asked to
  /// close, the nearest first, as saving and restoring make one test.
  static const int aiCoverageOtherGaps = 3;

  /// Times the AI may write a coverage gap's test, told each time what was
  /// wrong: a test not right by the third is seldom right later.
  static const int aiCoverageTestAttempts = 3;

  /// Longest code sent whole with the request for a coverage gap's test,
  /// in characters; a longer file is sent without its other bodies.
  static const int aiCoverageCodeChars = 12000;

  /// Most characters of the project's types sent with that request.
  static const int aiCoverageTypesChars = 8000;

  /// Changes to the code a test the AI wrote is tried against, each a run
  /// of a few seconds.
  static const int aiCoverageMutations = 3;

  /// Tests of the project sent as examples with that request.
  static const int aiCoverageExamples = 2;

  /// How much more an example counts for calling the code tested or faking
  /// a plugin it uses than for each other name it shows.
  static const int aiCoverageFirstWeight = 10;

  /// Longest test sent as an example, in characters.
  static const int aiCoverageExampleChars = 2500;

  /// Most characters of the existing test file sent with that request,
  /// enough for its imports, helpers and style.
  static const int aiCoverageTestChars = 5000;

  /// Longest reply still taken for a plan of what the AI will do, not an
  /// answer, in characters.
  static const int aiPlanMaxChars = 300;

  /// How many times one line of a reply may repeat before the reply counts
  /// as a loop, as a local model can write one line until its reply is cut.
  static const int aiRepeatedLineLimit = 3;

  /// Shortest word of a question or file name a question's search may use,
  /// in characters; shorter ones match too much to find anything.
  static const int aiSearchTermMinChars = 3;

  /// Shortest word the spelling check looks at, in characters.
  static const int spellingMinWordChars = 3;

  /// Memory of the smallest computer a 9B local model runs well on, in
  /// GB: it takes about 10 with [aiContextTokens] of context.
  static const int aiSmallModelMinMemoryGb = 16;

  /// Memory of the smallest computer a ~30B local model runs well on, in
  /// GB: it takes about 20 with [aiContextTokens] of context.
  static const int aiLargeModelMinMemoryGb = 32;

  /// Tokens the agent's conversation with the local model may reach
  /// before it drops the output of its oldest tool calls: room left in
  /// [aiContextTokens] for a reply and one more file part. Past the
  /// window, Ollama would cut the start of the conversation, the request
  /// with it, and read the rest again on every step, at a few hundred
  /// tokens per second that deep (on an M4 Max, qwen3-coder reads 1,200
  /// tokens per second near the start, 300 at 24k).
  static const int aiContextBudgetTokens = 24000;

  /// Share of [aiContextBudgetTokens] the agent's conversation is brought
  /// back under once it outgrows it, dropping the oldest outputs first:
  /// the latest ones, which the model is working from, stay, so it
  /// doesn't read them again.
  static const double aiContextKeptShare = 2 / 3;

  /// Characters per token when guessing a conversation's size: code runs
  /// about three, prose four, so this guess errs on the large side.
  static const int aiCharsPerToken = 3;

  /// Shortest tool output the agent drops to stay within
  /// [aiContextBudgetTokens]: shorter ones cost less than the note that
  /// replaces them saves.
  static const int aiDroppableOutputChars = 400;

  /// Times a model request is sent again after a retryable failure, such
  /// as a busy server or a local model's malformed tool call.
  static const int aiRequestRetries = 2;

  static const int aiReviewMaxItems = 15;

  /// Texts translated per model request: small enough to stay fast on a
  /// local model, large enough to save round trips.
  static const int aiTranslateBatch = 20;
  static const int aiReviewMinLiteralChars = 3;
  static const int aiReviewDuplicateMinLines = 6;
  static const double aiReviewDuplicateSimilarity = 0.75;
  static const int translationPreviewLines = 5;
  static const int doubleLineLimit = 2;

  /// Lines a side panel header's subtitle wraps to, such as the project's
  /// description, before it is cut short.
  static const int panelHeaderSubtitleMaxLines = 3;
  static const int largeFileThresholdMb = 10;
  static const int maxAllowedLargeFiles = 3;
  static const int maxScore = 100;

  /// Percent in one whole, to show a factor such as `125%`.
  static const int percent = 100;
  static const int warningScoreThreshold = 80;
  static const int criticalScoreThreshold = 50;

  /// Code coverage, in percent, from which the overview counts it all
  /// good: a great place for any project, what is left asking nothing.
  static const int goodCoverage = 90;

  /// Quality-score points each `dart analyze` error costs.
  static const int dartErrorPoints = 10;

  /// Most quality-score points `dart analyze` errors cost together.
  static const int dartErrorPointsMax = 50;

  /// Quality-score points each `dart analyze` warning costs.
  static const int dartWarningPoints = 2;

  /// Most quality-score points `dart analyze` warnings cost together.
  static const int dartWarningPointsMax = 20;

  /// Quality-score points each `dart analyze` info costs.
  static const int dartInfoPoints = 1;

  /// Most quality-score points `dart analyze` infos cost together.
  static const int dartInfoPointsMax = 10;

  /// Quality-score points each package at risk costs (discontinued, or at
  /// a version retracted or under a security advisory): as much as a
  /// `dart analyze` error, as it endangers the app as much.
  static const int riskyPackagePoints = dartErrorPoints;

  /// Most quality-score points packages at risk cost together.
  static const int riskyPackagePointsMax = 30;

  /// Most lines of a package's code the project may use for FIDE to
  /// offer to inline it: a small widget or helper, which the project can
  /// keep up itself, not a framework.
  static const int inlinePackageMaxLines = 1000;

  /// Days without a release after which a package is aging: its authors
  /// may be moving on.
  static const int packageAgingDays = daysPerYear;

  /// Days without a release after which a package is stale: likely
  /// unmaintained, so a bug or a new SDK may find it without a fix.
  static const int packageStaleDays = 2 * daysPerYear;

  /// Package-score points an aging package loses.
  static const int packageAgingPenalty = 25;

  /// Package-score points a stale package loses.
  static const int packageStalePenalty = 50;

  /// Package-score points a package with no pub points loses, the share
  /// of pub points it misses costing as much of these.
  static const int packagePointsPenaltyMax = 50;

  /// Package score under which a package is weak: stale and short of pub
  /// points, or aging with more than half of them missing. A stale package
  /// with every pub point, which pub.dev grants against the current SDK,
  /// is finished rather than abandoned, as Dart's own `path` is.
  static const int weakPackageScore = 50;

  /// Quality-score points each weak package costs: less than a package at
  /// risk, as nothing is known to be wrong with it yet.
  static const int weakPackagePoints = 2;

  /// Most quality-score points weak packages cost together.
  static const int weakPackagePointsMax = 10;

  /// Quality-score points each color below WCAG 2 level AA costs.
  static const int colorContrastPoints = 1;

  /// Most quality-score points colors below WCAG 2 level AA cost together.
  static const int colorContrastPointsMax = 10;

  static const int aiInputMaxLines = 3;
  static const int duplicateThreshold = 2;
  static const int gitHashShortLength = 7;
  static const int gitCommitDefaultCount = 10;
  static const int daysPerMonth = 30;
  static const int daysPerYear = 365;
  static const int logPreviewChars = 200;

  /// Most files and commands the Go to File palette lists.
  static const int quickOpenMaxResults = 50;

  /// Newest lines a command output log keeps, as many as the terminal:
  /// a long `flutter run` would otherwise grow it, and the work to show
  /// it, without limit.
  static const int outputLogMaxLines = terminalMaxLines;

  /// Lines an output panel's block holds on average: a line whose hash
  /// this divides ends its block, so blocks keep their lines as output
  /// streams in and the log drops its oldest, and only the blocks that
  /// changed are laid out again.
  static const int outputBlockLines = 64;

  /// Most lines an output panel's block holds, however its lines hash.
  static const int outputBlockMaxLines = outputBlockLines * 4;

  /// Most untracked files whose line counts Git remembers between reloads;
  /// past it the counts are forgotten and read again.
  static const int gitLineCountCacheLimit = 4096;

  /// Most untracked files Git counts the lines of at once, well under the
  /// open files a process may hold.
  static const int gitLineCountBatch = 32;

  /// Most compile errors code looks for the fix of at once, in the order
  /// the analysis tells them: the others wait for the next round, many gone
  /// once these are fixed.
  static const int compileErrorsFixedAtOnce = 60;

  /// Most rounds of finding fixes, making them and reading the errors left
  /// Fix Compile Errors takes, each fixing some or ruling one out.
  static const int compileFixRounds = 30;

  /// Most files changed since the last commit read for the renames made in
  /// them.
  static const int renamedFilesRead = 100;

  /// Most frames of a paused app's stack the debugger reads.
  static const int debugStackFramesMax = 100;

  /// Most fields, elements or entries of a value the debugger lists.
  static const int debugChildrenMax = 100;

  /// Most frames the Performance pane keeps, the last ones: two seconds at
  /// 60 frames a second.
  static const int performanceFramesMax = 120;

  const AppMetric._();
}
