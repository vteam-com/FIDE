// ignore: fcheck_hardcoded_strings

import 'package:fide/constants/core_constants.dart';

part 'app_strings.ai_strings.dart';
part 'app_strings.analyzer_strings.dart';
part 'app_strings.editor_strings.dart';
part 'app_strings.git_strings.dart';
part 'app_strings.localization_strings.dart';
part 'app_strings.package_strings.dart';
part 'app_strings.project_strings.dart';
part 'app_strings.quality_strings.dart';
part 'app_strings.run_strings.dart';
part 'app_strings.test_strings.dart';

/// Text the app shows, written once: the app is not localized, so its
/// text is named in one place instead. This class holds the words and
/// phrases several areas share (the counted nouns, the common actions,
/// [factSeparator]); each area's own text lives in its class, a part of
/// this library: [AiStrings], [AnalyzerStrings], [EditorStrings],
/// [GitStrings], [LocalizationStrings], [PackageStrings],
/// [ProjectStrings], [QualityStrings], [RunStrings] and [TestStrings].
class AppStrings {
  AppStrings._();

  /// What joins facts shown on one line (`12 files · 3 KB · DART`),
  /// everywhere.
  static const String factSeparator = ' · ';

  /// The `Remove Dead Code` text.
  static const String removeDeadCode = 'Remove Dead Code';

  /// What a fix that failed failed to do: `Failed to apply the fix: …`.
  static const String applyTheFix = 'apply the fix';

  /// The `How to Fix` text: an issue's best practice, findings and fixes.
  static const String howToFix = 'How to Fix';

  /// The `Write Test` text.
  static const String writeTest = 'Write Test';

  /// The `App Icons` text.
  static const String appIcons = 'App Icons';

  /// The `All good` text: the overview's measures needing nothing.
  static const String allGood = 'All good';

  /// The `Tests` text.
  static const String tests = 'Tests';

  /// The `Accessibility` text.
  static const String accessibility = 'Accessibility';

  /// The `Code coverage` text.
  static const String codeCoverage = 'Code coverage';

  /// The `Packages` text.
  static const String packages = 'Packages';

  /// The `Quality` text.
  static const String quality = 'Quality';

  /// The `Search` text: the left panel's tab searching the files.
  static const String search = 'Search';

  /// The `Git` text: the left panel's tab of the project's changes.
  static const String git = 'Git';

  /// The `Test` text: the left panel's tab verifying the project.
  static const String test = 'Test';

  /// A value that can't be read, such as a tool's version or an app's
  /// size.
  static const String unknown = 'Unknown';

  /// A value not known yet, such as the quality score while it is
  /// analyzed again.
  static const String pendingValue = '…';

  /// The `Spelling` text.
  static const String spelling = 'Spelling';

  /// The `Architecture` text.
  static const String architecture = 'Architecture';

  /// The `Cancel` text.
  static const String cancel = 'Cancel';

  /// The `Close` text.
  static const String close = 'Close';

  /// The `Close Document` text.
  static const String closeDocument = 'Close Document';

  /// The `Colors used` text.
  static const String colorsUsed = 'Colors used';

  /// The `Create` text.
  static const String create = 'Create';

  /// The `Dart` text.
  static const String dart = 'Dart';

  /// The `Data` text.
  static const String data = 'Data';

  /// The `Discard` text.
  static const String discard = 'Discard';

  /// The `Explorer` text.
  static const String explorer = 'Explorer';

  /// The `File` text.
  static const String file = 'File';

  /// The `Find` text.
  static const String find = 'Find';

  /// The `Find Next` text.
  static const String findNext = 'Find Next';

  /// The `Find Previous` text.
  static const String findPrevious = 'Find Previous';

  /// The `Fix` text.
  static const String fix = 'Fix';

  /// The `Ask AI` text: the AI panel's free-form action, and the editor's
  /// action quoting the code at the caret in its prompt.
  static const String askAi = 'Ask AI';

  /// The `Fix All` text.
  static const String fixAll = 'Fix All';

  /// The `Fix with AI` text.
  static const String fixWithAi = 'Fix with AI';

  /// The `Planning…` text: the first step of a task planning its edits.
  static const String planning = 'Planning…';

  /// The `Go Back` text.
  static const String goBack = 'Go Back';

  /// The `Go Forward` text.
  static const String goForward = 'Go Forward';

  /// The `Go to Definition` text.
  static const String goToDefinition = 'Go to Definition';

  /// The `Go to Line` text.
  static const String goToLine = 'Go to Line';

  /// The `Icons` text.
  static const String icons = 'Icons';

  /// The `More Actions` text: the tooltip of a row's ⋮ button.
  static const String moreActions = 'More Actions';

  /// The `Information message` text.
  static const String informationMessage = 'Information message';

  /// The `Localization` text.
  static const String localization = 'Localization';

  /// The right panel's tab of the project's strings: localization,
  /// unlocalized and repeated strings, spelling.
  static const String strings = 'Strings';

  /// The action listing an unknown word as right in the project's cSpell
  /// word list.
  static const String acceptWord = 'Accept Word';

  /// The `Move` text.
  static const String move = 'Move';

  /// The `No project is open` text.
  static const String noProjectIsOpen = 'No project is open';

  /// The `No file of the project imports it` text.
  static const String noFileImportsIt = 'No file of the project imports it';

  /// The `Remove` text.
  static const String remove = 'Remove';

  /// The title of the task adding [name], such as a language or a
  /// platform.
  static String addNamed(String name) => 'Add $name';

  /// The title of the task removing [name], such as a language or a
  /// platform.
  static String removeNamed(String name) => '$remove $name';

  /// What a failed removal names: `Failed to remove German`.
  static const String removeVerb = 'remove';

  /// What a failed addition names: `Failed to add German`.
  static const String addVerb = 'add';

  /// The `Renamed` text.
  static const String renamed = 'Renamed';

  /// The step of setting localization up, shown while it runs.
  static const String settingUpLocalization = 'Setting up localization…';

  /// The button picking a file or folder in a dialog.
  static const String choose = 'Choose…';

  /// The command opening the caret's menu of actions.
  static const String showActions = 'Show Actions';

  /// The button showing a center [view] by its name, such as
  /// `Show Architecture`.
  static String showView(String view) => 'Show $view';

  /// The command showing a canvas or the UI at its actual size.
  static const String actualSize = 'Actual Size';

  /// Fitting a canvas's content in its view, such as a graph.
  static const String fitToView = 'Fit to View';

  /// A required tool's status when FIDE cannot find it, such as Git's.
  static const String notFound = 'Not Found';

  /// The Flutter SDK, as a dependency source and a required tool.
  static const String flutterSdk = 'Flutter SDK';

  /// Why a folder picked as a project failed to open.
  static const String notAFlutterProject =
      'make sure it is a valid Flutter project';

  /// What the app says when [action] failed, such as `load the project`,
  /// with the [reason] it failed: every failure reads alike.
  static String failed(String action, String reason) =>
      'Failed to $action: $reason';

  /// The `Format File` text.
  static const String formatFile = 'Format File';

  /// Opening a file, or a place in it, in FIDE's editor.
  static const String openInFide = 'Open in FIDE';

  /// The `Copy` text: the tooltip of the button opening a file's copies.
  static const String copy = 'Copy';

  /// The `Copy Findings` text: every button copying findings to share.
  static const String copyFindings = 'Copy Findings';

  /// The confirmation once findings are copied.
  static const String findingsCopied = 'Findings copied';

  /// Copying the text a message bar shows.
  static const String copyMessage = 'Copy Message';

  /// Start of a line telling why something failed: the AI's reply, a
  /// failed agent tool's result, a new-project step that threw.
  static const String errorPrefix = 'Error: ';

  /// The left panel's tab launching and debugging the app.
  static const String runAndDebug = 'Run & Debug';

  /// The `Save` text.
  static const String save = 'Save';

  /// The `Settings` text.
  static const String settings = 'Settings';

  /// The `Size` text: a label naming a size.
  static const String size = 'Size';

  /// The tooltip of the debug toolbar's button stopping the app debugged.
  static const String stop = 'Stop';

  /// Closes a console run or an AI reply the user stopped.
  static const String stopped = '⏹ Stopped';

  /// The `Text` text.
  static const String text = 'Text';

  /// The `Wrap Lines` text: the toggle wrapping long lines instead of
  /// scrolling them sideways.
  static const String wrapLines = 'Wrap Lines';

  /// The `Zoom In` text.
  static const String zoomIn = 'Zoom In';

  /// The `Zoom Out` text.
  static const String zoomOut = 'Zoom Out';

  // The Packages tab's Disk Usage pane.

  /// The action deleting what builds write (`RunActions.clean`), in the
  /// Run & Debug tab and on Disk Usage's rows alike.
  static const String clean = 'Clean';

  /// What [clean] does, its tooltip wherever offered.
  static const String cleanDescription =
      'Delete build/ and .dart_tool/ (flutter clean); the next build '
      'writes them again';

  // Nouns counted with `LocaleNumber.count`, which adds the plural `s`.

  /// The `call` noun, as counted: `1 call`.
  static const String callNoun = 'call';

  /// The `channel` noun, as counted: `1 channel`.
  static const String channelNoun = 'channel';

  /// The `class` noun, as counted: `1 class`.
  static const String classNoun = 'class';

  /// The `compile error` noun, as counted: `1 compile error`.
  static const String compileErrorNoun = 'compile error';

  /// The `color` noun, as counted: `1 color`.
  static const String colorNoun = 'color';

  /// The `day` noun, as counted: `1 day`.
  static const String dayNoun = 'day';

  /// The `declaration` noun, as counted: `1 declaration`.
  static const String declarationNoun = 'declaration';

  /// The `dialog` noun, as counted: `1 dialog`.
  static const String dialogNoun = 'dialog';

  /// The `element` noun, as counted: `1 element`.
  static const String elementNoun = 'element';

  /// The `entry point` noun, as counted: `1 entry point`.
  static const String entryPointNoun = 'entry point';

  /// The `error` noun, as counted: `1 error`.
  static const String errorNoun = 'error';

  /// A thing asking to be looked at, counted.
  static const String warningNoun = 'warning';

  /// The `file` noun, as counted: `1 file`.
  static const String fileNoun = 'file';

  /// The `number` noun, as counted: `1 number`.
  static const String numberNoun = 'number';

  /// The `constant` noun, as counted: `1 constant`.
  static const String constantNoun = 'constant';

  /// The `caller` noun, as counted: `1 caller`.
  static const String callerNoun = 'caller';

  /// The `finding` noun, as counted: `1 finding`.
  static const String findingNoun = 'finding';

  /// The `function` noun, as counted: `1 function`.
  static const String functionNoun = 'function';

  /// The `folder` noun, as counted: `1 folder`.
  static const String folderNoun = 'folder';

  /// The `hand-written member` noun, as counted: `1 hand-written member`.
  static const String handWrittenMemberNoun = 'hand-written member';

  /// The `import` noun, as counted: `1 import`.
  static const String importNoun = 'import';

  /// The `issue` noun, as counted: `1 issue`.
  static const String issueNoun = 'issue';

  /// The `key` noun, as counted: `1 key`.
  static const String keyNoun = 'key';

  /// The `layer` noun, as counted: `1 layer`.
  static const String layerNoun = 'layer';

  /// The `line` noun, as counted: `1 line`.
  static const String lineNoun = 'line';

  /// The `Dart file` noun, as counted: `1 Dart file`.
  static const String dartFileNoun = 'Dart file';

  /// The `test` noun, as counted: `1 test`.
  static const String testNoun = 'test';

  /// The `missing translation` noun, as counted: `1 missing translation`.
  static const String missingTranslationNoun = 'missing translation';

  /// Every package at its latest version, nothing to review.
  static const String allUpToDate = 'All up to date';

  /// The packages to review, [packages] counted: `3 packages to review`.
  static String packagesToReview(String packages) => '$packages to review';

  /// How to measure the code coverage before it was.
  static const String runAllTestsToMeasure =
      'Run All Tests in the Test panel to measure it';

  /// The `month` noun, as counted: `1 month`.
  static const String monthNoun = 'month';

  /// The `name` noun, as counted: `1 name`.
  static const String nameNoun = 'name';

  /// The `occurrence` noun, as counted: `1 occurrence`.
  static const String occurrenceNoun = 'occurrence';

  /// The `package` noun, as counted: `1 package`.
  static const String packageNoun = 'package';

  /// The `parameter` noun, as counted: `1 parameter`.
  static const String parameterNoun = 'parameter';

  /// The `place` noun, as counted: `1 place`.
  static const String placeNoun = 'place';

  /// The `pod` noun, as counted: `1 pod`.
  static const String podNoun = 'pod';

  /// The `problem` noun, as counted: `1 problem`.
  static const String problemNoun = 'problem';

  /// The `project` noun, as counted: `1 project`.
  static const String projectNoun = 'project';

  /// The `string` noun, as counted: `1 string`.
  static const String stringNoun = 'string';

  /// The `test statement` noun, as counted: `1 test statement`.
  static const String testStatementNoun = 'test statement';

  /// The `use` noun, as counted: `1 use`.
  static const String useNoun = 'use';

  /// The `view` noun, as counted: `1 view`.
  static const String viewNoun = 'view';

  /// The `week` noun, as counted: `1 week`.
  static const String weekNoun = 'week';

  /// The `widget` noun, as counted: `1 widget`.
  static const String widgetNoun = 'widget';

  /// The `word` noun, as counted: `1 word`.
  static const String wordNoun = 'word';

  /// The `year` noun, as counted: `1 year`.
  static const String yearNoun = 'year';

  /// The plural of [classNoun], which takes `es`.
  static const String classesNoun = 'classes';

  /// The `commit` noun, as counted: `1 commit`.
  static const String commitNoun = 'commit';

  /// The `info` noun, as counted: `1 info`, as `dart analyze` names its
  /// least serious diagnostics.
  static const String infoNoun = 'info';

  /// The `part` noun, as counted: `1 part`.
  static const String partNoun = 'part';

  /// The `platform` noun, as counted: `1 platform`.
  static const String platformNoun = 'platform';

  /// The `role` noun, as counted: `1 role`.
  static const String roleNoun = 'role';

  /// The `time` noun, as counted: `1 time`.
  static const String timeNoun = 'time';

  // Words agreeing with a number, picked with `num.choose`.

  /// The pronoun of one thing, as `num.choose` picks it.
  static const String itPronoun = 'it';

  /// The pronoun of several things, as `num.choose` picks it.
  static const String themPronoun = 'them';

  /// The verb `be` agreeing with one thing.
  static const String isVerb = 'is';

  /// The verb `be` agreeing with several things.
  static const String areVerb = 'are';

  /// The `Refresh` text: `RefreshButton`'s tooltip unless it names its check.
  static const String refresh = 'Refresh';

  /// Reading the open project's Git state again: the File menu's item and
  /// the Git tab's [refresh], one action.
  static const String refreshGitStatus = 'Refresh Git Status';

  /// Putting a file back as committed, or an audio file as saved.
  static const String discardChanges = 'Discard Changes';

  /// The `change` noun, as counted: `1 change`.
  static const String changeNoun = 'change';

  /// The AI panel's setup section.
  static const String setup = 'Setup';

  /// The label of when something was made or changed.
  static const String date = 'Date';

  /// What the title bar names the app as while no project is open.
  static const String appTagline = 'The Flutter IDE';

  /// What an ARB file holds, counted.
  static const String translationNoun = 'translation';

  /// The `unknown word` noun, as counted.
  static const String unknownWordNoun = 'unknown $wordNoun';

  /// A problem's [title] and how much of it was found, [count] such as
  /// `3 packages`: `Held Back: 3 packages`.
  static String countedTitle(String title, String count) => '$title: $count';

  /// The `distinct word` noun, as counted.
  static const String distinctWordNoun = 'distinct $wordNoun';

  /// The `Left` text.
  static const String left = 'Left';

  /// The `Bottom` text.
  static const String bottom = 'Bottom';

  /// The `Right` text.
  static const String right = 'Right';

  /// The `{label} Panel: Show, Hide` text, given its values.
  static String labelPanelShowHide(String label) => '$label Panel: Show, Hide';

  /// A task's step writing [what], such as `3 files` or one file's path:
  /// `Writing 3 files…`.
  static String writing(String what) => 'Writing $what…';

  /// Where a list of places is at: [position] of [count], such as `2 of 5`.
  static String positionOf(Object position, Object count) =>
      '$position of $count';

  /// [action] on [name], such as a task's title (`Upgrade intl`) or what
  /// a failure names (`add German`).
  static String actionOn(String action, String name) => '$action $name';

  /// A toggle's tooltip: its [name], then whether it [isOn]: `Wrap (ON)`.
  static String toggleState(String name, {required bool isOn}) =>
      '$name (${isOn ? 'ON' : 'OFF'})';

  /// Why a file or folder can't be written at [path]: `{path} already
  /// exists`.
  static String alreadyExists(String path) => '$path already exists';

  /// The outcome of [what], a command or task such as `Build`, once it
  /// ended with [exitCode]: `Build failed with exit code 1`.
  static String failedWithExitCode(String what, int exitCode) =>
      '$what failed with exit code $exitCode';

  /// Why a change, [change] such as `Moving it`, is refused: it would add
  /// the Layers issue fCheck reports as [issue].
  static String wouldAddLayersIssue(String change, String issue) =>
      '$change would add a Layers issue fCheck reports: $issue';

  /// The `analyze the project` text.
  static const String analyzeTheProject = 'analyze the project';

  /// An image's size: `{width} × {height} px`.
  static String widthHeightPx(int? width, int? height) => '$width × $height px';

  /// The `{problems} on {platforms}` text, given its values.
  static String problemsOnPlatforms(String problems, String platforms) =>
      '$problems on $platforms';

  /// The `Success message` text.
  static const String successMessage = 'Success message';

  /// The `Warning message` text.
  static const String warningMessage = 'Warning message';

  /// The `Error message` text.
  static const String errorMessage = 'Error message';

  /// The `{findings} in {files}` text, given its values.
  static String findingsInFiles(String findings, String files) =>
      '$findings in $files';

  /// The `Widgets` text.
  static const String widgets = 'Widgets';

  /// The `Success` text.
  static const String success = 'Success';

  /// The `Failed` text.
  static const String failedStatus = 'Failed';

  /// The `Terminal` text.
  static const String terminal = 'Terminal';

  /// The `{inMinutes} min ago` text, given its values.
  static String inMinutesMinAgo(int inMinutes) => '$inMinutes min ago';

  /// The `{counted} ago` text, given its values.
  static String countedAgo(String counted) => '$counted ago';

  /// The `now` text.
  static const String now = 'now';

  /// The `today` text.
  static const String today = 'today';

  /// The `yesterday` text.
  static const String yesterday = 'yesterday';

  /// The `or` text.
  static const String or = ' or ';

  /// The `{files} changed since: run them again` text, given its values.
  static String filesChangedSinceRunThemAgain(String files) =>
      '$files changed since: run them again';

  /// The `{files} not loaded by any test run` text, given its values.
  static String filesNotLoadedByAnyTest(String files) =>
      '$files not loaded by any test run';

  /// The `Stop (Esc)` text.
  static const String stopEsc = '$stop ($esc)';

  /// The `Install` text.
  static const String install = 'Install';

  /// The `Install {name}` text, given its values.
  static String installName(String name) => 'Install $name';

  /// The `Analyzing project with fCheck…` text.
  static const String analyzingProjectWithFCheck =
      'Analyzing project with fCheck…';

  /// The `Could not open link: {url}` text, given its values.
  static String couldNotOpenLinkUrl(String url) => 'Could not open link: $url';

  /// The `Filter…` text.
  static const String filter = 'Filter…';

  /// The `System` text.
  static const String system = 'System';

  /// The `Light` text.
  static const String light = 'Light';

  /// The `Dark` text.
  static const String dark = 'Dark';

  /// The `the last run took {elapsedLabel}` text, given its values.
  static String theLastRunTookElapsedLabel(String elapsedLabel) =>
      'the last run took $elapsedLabel';

  /// The `Running for {ran}` text, given its values.
  static String runningForRan(String ran) => 'Running for $ran';

  /// The `Running for {ran}, longer than {last}` text, given its values.
  static String runningForRanLongerThanLast(String ran, String? last) =>
      'Running for $ran, longer than $last';

  /// The `{ran}{factSeparator}~{elapsedLabel} left` text, given its values.
  static String ranAndTimeLeft(
    String ran,
    String factSeparator,
    String elapsedLabel,
  ) => '$ran$factSeparator~$elapsedLabel left';

  /// The `Running for {ran}; about {elapsedLabel} left, as {last}` text, given its values.
  static String runningForAboutLeft(
    String ran,
    String elapsedLabel,
    String? last,
  ) => 'Running for $ran; about $elapsedLabel left, as $last';

  /// The `Launched in` text.
  static const String launchedIn = 'Launched in';

  /// The `Took` text.
  static const String took = 'Took';

  /// The `Expected, as {last}` text, given its values.
  static String expectedAsLast(String? last) => 'Expected, as $last';

  /// The `Loading {loadingPath}…` text, given its values.
  static String loadingLoadingPath(String loadingPath) =>
      'Loading $loadingPath…';

  /// The `and` text.
  static const String and = ' and ';

  /// The `public {classNoun}` text, given its values.
  static String publicClassNoun(String classNoun) => 'public $classNoun';

  /// The `load the project` text.
  static const String loadTheProject = 'load the project';

  /// The `Info` text.
  static const String info = 'Info';

  /// The `Preview` text.
  static const String preview = 'Preview';

  /// The `Analyzer` text.
  static const String analyzer = 'Analyzer';

  /// The `{oltip} {alt}-click: Large` text, given its values.
  static String oltipAltClickLarge(String oltip, String alt) =>
      '$oltip\n$alt-click: Large';

  /// The `Nothing was changed` text.
  static const String nothingWasChanged = 'Nothing was changed';

  /// The `write the changes` text.
  static const String writeTheChanges = 'write the changes';

  /// The `Cancelled; nothing changed` text.
  static const String cancelledNothingChanged = 'Cancelled; nothing changed';

  /// The `Esc` text.
  static const String esc = 'Esc';

  /// The Control key, as Windows and Linux name it.
  static const String ctrlKey = 'Ctrl';

  /// The Alt key, as Windows and Linux name it.
  static const String altKey = 'Alt';

  /// The Shift key, as Windows and Linux name it.
  static const String shiftKey = 'Shift';

  /// The Enter key, as Windows and Linux name it.
  static const String enterKey = 'Enter';

  /// What joins the keys of a shortcut on Windows and Linux: `Ctrl+S`.
  static const String keySeparator = '+';

  /// The `Two of the changes this fix plans touch the same code, so…` text.
  static const String twoOfTheChangesThis =
      'Two of the changes this fix plans touch the same code, so it '
      'was not applied: no file changed';

  /// The `Cancelling after this step…` text.
  static const String cancellingAfterThisStep = 'Cancelling after this step…';

  /// The `{debugName} ended before answering` text, given its values.
  static String debugNameEndedBeforeAnswering(String debugName) =>
      '$debugName ended before answering';

  /// The `{host} answered {statusCode} {reasonPhrase}` text, given its values.
  static String hostAnsweredStatusCodeReasonPhrase(
    String host,
    int statusCode,
    String reasonPhrase,
  ) => '$host answered $statusCode $reasonPhrase';

  /// The `{executable} {arguments} failed: {stderr}` text, given its values.
  static String executableArgumentsFailedStderr(
    String executable,
    String arguments,
    String stderr,
  ) => '$executable $arguments failed: $stderr';

  /// The `{action} would break the build, so nothing was changed: {…` text, given its values.
  static String actionWouldBreakTheBuildSo(String action, String problems) =>
      '$action would break the build, so nothing was changed:\n'
      '$problems';

  /// The `pubspec.yaml has no name` text.
  static const String pubspecYamlHasNoName = 'pubspec.yaml has no name';

  /// The `Flutter SDK not found` text.
  static const String flutterSdkNotFound = 'Flutter SDK not found';

  /// The `Clear` text.
  static const String clear = 'Clear';

  /// The `Copied to clipboard` text.
  static const String copiedToClipboard = 'Copied to clipboard';

  /// The `Open on {site}` text, given its values.
  static String openOnSite(String site) => 'Open on $site';
}
