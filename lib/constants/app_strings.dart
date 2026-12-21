// ignore: fcheck_hardcoded_strings

/// Text the app shows, written once here: the app is not localized,
/// so its text is named in one place instead.
class AppStrings {
  AppStrings._();

  /// What joins facts shown on one line (`12 files · 3 KB · DART`),
  /// everywhere.
  static const String factSeparator = ' · ';

  /// The `Ignore in Code` text: writing the comment that leaves a place
  /// out of a check.
  static const String ignoreInCode = 'Ignore in Code';

  /// The `Ignore in Coverage` text.
  static const String ignoreInCoverage = 'Ignore in Coverage';

  /// The `Remove Dead Code` text.
  static const String removeDeadCode = 'Remove Dead Code';

  /// The `Remove Dead Parameters` text.
  static const String removeDeadParameters = 'Remove Dead Parameters';

  /// The `Remove Parameter` text: removing one dead parameter.
  static const String removeParameter = 'Remove Parameter';

  /// What a fix that failed failed to do: `Failed to apply the fix: …`.
  static const String applyTheFix = 'apply the fix';

  /// The step a finding's own fix is at while it writes.
  static const String applyingTheFix = 'Applying the fix…';

  /// The `How to Fix` text: an issue's best practice, findings and fixes.
  static const String howToFix = 'How to Fix';

  /// The Info tab's section listing the quality issues found on the
  /// editor caret's line.
  static const String onThisLine = 'On This Line';

  /// The `Write Test` text.
  static const String writeTest = 'Write Test';

  /// The `App Icons` text.
  static const String appIcons = 'App Icons';

  /// The `ARB files are valid JSON` text.
  static const String arbValid = 'ARB files are valid JSON';

  /// The `All checks pass` text: the overview's verdict on a project
  /// whose quality needs nothing.
  static const String allChecksPass = 'All checks pass';

  /// The `All good` text: the overview's measures needing nothing.
  static const String allGood = 'All good';

  /// The `At a glance` text: the overview's plain facts about the code.
  static const String atAGlance = 'At a glance';

  /// The `Needs attention` text: the overview's verdict on a project
  /// whose quality asks the user to act.
  static const String needsAttention = 'Needs attention';

  /// The `Nothing worth a look` text.
  static const String nothingWorthALook = 'Nothing worth a look';

  /// The `Worth a look` text: the overview's issues and measures asking
  /// the user to act.
  static const String worthALook = 'Worth a look';

  /// The `Recent Files` text: the files the open project showed last,
  /// listed in the Info tab while nothing is selected.
  static const String recentFiles = 'Recent Files';

  /// The `Reopen All` text.
  static const String reopenAll = 'Reopen All';

  /// The `App` text: what the app holds, apart from its tests, such as
  /// the words users read.
  static const String app = 'App';

  /// The `Tests` text.
  static const String tests = 'Tests';

  /// The `Accessibility` text.
  static const String accessibility = 'Accessibility';

  /// The `Code coverage` text.
  static const String codeCoverage = 'Code coverage';

  /// The `Packages` text.
  static const String packages = 'Packages';

  /// The `Platforms` text.
  static const String platforms = 'Platforms';

  /// The `Quality` text.
  static const String quality = 'Quality';

  /// What leads from a value before a change to the value after it, such
  /// as the quality score after a fix: `82% → 87%`.
  static const String becomes = '→';

  /// A value not known yet, such as the quality score while it is
  /// analyzed again.
  static const String pendingValue = '…';

  /// The `Spelling` text.
  static const String spelling = 'Spelling';

  /// The `Architecture` text.
  static const String architecture = 'Architecture';

  /// What the architecture views say when no Dart file imports another.
  static const String noImports = 'No Dart files import one another yet';

  /// The `Below are the duplicate code pairs and repeated string literals fcheck found. Decide which are real duplication worth removing; for each, name the files involved and the shared helper, widget or constant to extract.` text.
  static const String aiReviewDuplicates =
      'Below are the duplicate code pairs and repeated string literals fcheck found. Decide which are real duplication worth removing; for each, name the files involved and the shared helper, widget or constant to extract.';

  /// The `Below are the largest classes, the most coupled files and the layer violations fcheck found, with the source of the largest classes. Check them against the SOLID principles: single responsibility, open/closed, Liskov substitution, interface segregation and dependency inversion. For each violation, name the principle, the file and class, and the change that fixes it.` text.
  static const String aiReviewSolid =
      'Below are the largest classes, the most coupled files and the layer violations fcheck found, with the source of the largest classes. Check them against the SOLID principles: single responsibility, open/closed, Liskov substitution, interface segregation and dependency inversion. For each violation, name the principle, the file and class, and the change that fixes it.';

  /// The `Cancel` text.
  static const String cancel = 'Cancel';

  /// The `Close` text.
  static const String close = 'Close';

  /// The `Color` text: a label naming a color.
  static const String color = 'Color';

  /// The `Close Document` text.
  static const String closeDocument = 'Close Document';

  /// The `Colors used` text.
  static const String colorsUsed = 'Colors used';

  /// The `Create` text.
  static const String create = 'Create';

  /// The `Dart` text.
  static const String dart = 'Dart';

  /// The `DartLanguageServer` text.
  static const String dartLanguageServer = 'DartLanguageServer';

  /// The `Data` text.
  static const String data = 'Data';

  /// The `Data ids written in several places: name each once, so a typo in one copy can't break the code.` text.
  static const String repeatedDataIds =
      'Data ids written in several places: name each once, so a typo in one copy can\'t break the code.';

  /// The `−` text marking a deleted diff line, a minus sign rather than a
  /// hyphen, as wide as the `+` of `DiffLine.addedSign`.
  static const String diffDeletedMark = '\u2212';

  /// The `Discard` text.
  static const String discard = 'Discard';

  /// The `Discard Change` text: a diff's change put back as committed.
  static const String discardChange = 'Discard Change';

  /// The `Every fCheck analyzer at 100%, nothing from dart analyze nor the color contrast check` text.
  static const String qualityAllClear =
      'Every fCheck analyzer at 100%, nothing from dart analyze nor the color contrast check';

  /// The `Explorer` text.
  static const String explorer = 'Explorer';

  /// The `Extract Dialog` text.
  static const String extractDialog = 'Extract Dialog';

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

  /// The `Fix Errors` text: the console's AI button on errors other than
  /// a failed build's.
  static const String fixErrors = 'Fix Errors';

  /// Where the errors Fix Errors sends come from, in the Test tab.
  static const String aiErrorsOfTests = 'a test run';

  /// Where the errors Fix Errors sends come from, in the Run tab.
  static const String aiErrorsOfApp = 'running the app';

  /// The `Fix the cause of these errors from …` text: the request Fix
  /// Errors sends the AI, before the errors.
  static String aiFixErrorsRequest(String source) =>
      'Fix the cause of these errors from $source in the project\'s code. '
      'Find where each comes from in the stack trace, read that code, and '
      'change what is wrong, not the test checking it unless the test is '
      'wrong.';

  /// The `Fix Size in Code: the code sets this size; resize the preview or switch its width or height to change it` text.
  static const String previewSizeInCode =
      'Fix Size in Code: the code sets this size; resize the preview or switch its width or height to change it';

  /// The `Fix with AI` text.
  static const String fixWithAi = 'Fix with AI';

  /// The `Fix Word` text.
  static const String fixWord = 'Fix Word';

  /// The `Match Case` text.
  static const String matchCase = 'Match Case';

  /// The `Match Whole Word` text.
  static const String matchWholeWord = 'Match Whole Word';

  /// The `Planning…` text: the first step of a task planning its edits.
  static const String planning = 'Planning…';

  /// The `Replace` text.
  static const String replace = 'Replace';

  /// The `Replace All` text.
  static const String replaceAll = 'Replace All';

  /// The `Go Back` text.
  static const String goBack = 'Go Back';

  /// The `Go Forward` text.
  static const String goForward = 'Go Forward';

  /// The `Go to Definition` text.
  static const String goToDefinition = 'Go to Definition';

  /// The `Go to Line` text.
  static const String goToLine = 'Go to Line';

  /// The `Grouped by how the code uses each string, shown under it. FIDE fixes the checked strings at once; the AI fixes the others. Open a string to check it in the code.` text.
  static const String stringReviewIntro =
      'Grouped by how the code uses each string, shown under it. FIDE fixes the checked strings at once; the AI fixes the others. Open a string to check it in the code.';

  /// The `Icons` text.
  static const String icons = 'Icons';

  /// The `Initialize Localization` text: the Strings tab's task setting
  /// localization up.
  static const String initializeLocalization = 'Initialize Localization';

  /// The `More Actions` text: the tooltip of a row's ⋮ button.
  static const String moreActions = 'More Actions';

  /// The `Information message` text.
  static const String informationMessage = 'Information message';

  /// The `Localization` text.
  static const String localization = 'Localization';

  /// The `Localize` text.
  static const String localize = 'Localize';

  /// The right panel's tab of the project's strings: localization,
  /// unlocalized and repeated strings, spelling.
  static const String strings = 'Strings';

  /// The `Widget` text: a label naming a widget class.
  static const String widget = 'Widget';

  /// The action listing the unknown words shown as right in the project's
  /// cSpell word list.
  static const String acceptAll = 'Accept All';

  /// The action writing Ignore in Code at every place of the unknown words
  /// shown.
  static const String ignore = 'Ignore';

  /// The action listing an unknown word as right in the project's cSpell
  /// word list.
  static const String acceptWord = 'Accept Word';

  /// The action searching the project for a name.
  static const String searchInFiles = 'Search in Files';

  /// The `localize it, getting a BuildContext where it is shown if needed` text.
  static const String aiLocalizeString =
      'localize it, getting a BuildContext where it is shown if needed';

  /// The `Localized` text.
  static const String localized = 'Localized';

  /// The `localizes the hardcoded strings users read that are passed, where no BuildContext is, to a widget's String field, by making the field a lookup function the widget calls with its context` text.
  static const String passLookupPurpose =
      'localizes the hardcoded strings users read that are passed, where no BuildContext is, to a widget\'s String field, by making the field a lookup function the widget calls with its context';

  /// The `make it a constant of DataKeys, the class holding the project's string constants` text.
  static const String aiMakeConstant =
      'make it a constant of DataKeys, the class holding the project\'s string constants';

  /// The `Nothing left to fix` text: a quick fix found nothing to change.
  static const String nothingLeftToFix = 'Nothing left to fix';

  /// The `Adding the recommended lint rules…` text: Add Lint Rules' first
  /// step.
  static const String addingLintRules = 'Adding the recommended lint rules…';

  /// The `Applying dart fix…` text: Add Lint Rules fixing what the rules
  /// report.
  static const String applyingDartFixes = 'Applying dart fix…';

  /// The `The project already turns on lint rules` text: Add Lint Rules
  /// found nothing to do.
  static const String projectLintsAlready =
      'The project already turns on lint rules';

  /// The `applies the fixes dart fix has for the diagnostics dart analyze lists` text.
  static const String applyDartFixesPurpose =
      'applies the fixes dart fix has for the diagnostics dart analyze lists';

  /// The `makes each widget's public State private and moves every other public class but one of each file into its own file, updating imports across the project` text.
  static const String splitClassesPurpose =
      'makes each widget\'s public State private and moves every other public class but one of each file into its own file, updating imports across the project';

  /// The `makes the hardcoded strings the code compares or looks up, such as Firestore collection and field names, named constants` text.
  static const String makeConstantsPurpose =
      'makes the hardcoded strings the code compares or looks up, such as Firestore collection and field names, named constants';

  /// The `makes each magic number a named constant of its file, typed and named after where it is written` text.
  static const String makeNumberConstantsPurpose =
      'makes each magic number a named constant of its file, typed and named after where it is written';

  /// The `Markdown` text.
  static const String markdown = 'Markdown';

  /// The `Modified` text.
  static const String modified = 'Modified';

  /// The `Move` text.
  static const String move = 'Move';

  /// The `Move All` text.
  static const String moveAll = 'Move All';

  /// The `moves each widget's State beside its widget, in its file, removes from the tests every statement reaching into it, with the tests left empty and the imports no longer used, and makes it private when no other file of the app names it` text.
  static const String fixStatesPurpose =
      'moves each widget\'s State beside its widget, in its file, removes from the tests every statement reaching into it, with the tests left empty and the imports no longer used, and makes it private when no other file of the app names it';

  /// The `moves the hardcoded strings users read into the ARB files and looks them up through the generated class` text.
  static const String localizeStringsPurpose =
      'moves the hardcoded strings users read into the ARB files and looks them up through the generated class';

  /// The `moves translations written by hand in the generated localizations classes into the ARB files, once` text.
  static const String migrateToArbPurpose =
      'moves translations written by hand in the generated localizations classes into the ARB files, once';

  /// The `New name` text.
  static const String newName = 'New name';

  /// The `Next Steps` text.
  static const String nextSteps = 'Next Steps';

  /// The `No answer: the AI repeated itself. Ask again, or narrow the question.` text.
  static const String aiRepeatedNoAnswer =
      'No answer: the AI repeated itself. Ask again, or narrow the question.';

  /// The `No answer: the AI stopped before finding one. Ask again, or narrow the question.` text.
  static const String aiStoppedNoAnswer =
      'No answer: the AI stopped before finding one. Ask again, or narrow the question.';

  /// The `No file selected` text.
  static const String noFileSelected = 'No file selected';

  /// The `No Previews` text.
  static const String noPreviews = 'No Previews';

  /// The `No project is open` text.
  static const String noProjectIsOpen = 'No project is open';

  /// The `Not built` text.
  static const String notBuilt = 'Not built';

  /// The `Not judged` text.
  static const String notJudged = 'Not judged';

  /// The `Original` text.
  static const String original = 'Original';

  /// The `No file of the project imports it` text.
  static const String noFileImportsIt = 'No file of the project imports it';

  /// The `Reading where the project uses it…` text.
  static const String readingPackageUsage =
      'Reading where the project uses it…';

  /// How `flutter pub outdated` says a newer version can't resolve with the
  /// other dependencies: the `may not be mutually compatible` text.
  static const String mayNotBeMutuallyCompatible =
      'may not be mutually compatible';

  /// The `raises every dependency constraint in pubspec.yaml to its latest resolvable version and runs flutter pub get` text.
  static const String upgradePackagesPurpose =
      'raises every dependency constraint in pubspec.yaml to its latest resolvable version and runs flutter pub get';

  /// The `Remove` text.
  static const String remove = 'Remove';

  /// The `Removed` text.
  static const String removed = 'Removed';

  /// The `removes the parameters every call gives the same value, …` text.
  static const String removeDeadParametersPurpose =
      'removes the parameters every call gives the same value, writing that value where the function reads it, and the arguments the calls pass them';

  /// The `deletes the files nothing reaches, with the tests testing only them, and removes the classes, functions, methods and local variables nothing uses, with the imports only they used` text.
  static const String removeDeadCodePurpose =
      'deletes the files nothing reaches, with the tests testing only them, and removes the classes, functions, methods and local variables nothing uses, with the imports only they used';

  /// The `removes the ARB keys the code never uses from every ARB file, with their metadata, and regenerates the classes` text.
  static const String removeUnusedKeysPurpose =
      'removes the ARB keys the code never uses from every ARB file, with their metadata, and regenerates the classes';

  /// The `Rename…` menu item, opening the prompt for the new name.
  static const String renameMenu = 'Rename…';

  /// The `Rename` button, confirming the new name.
  static const String renameAction = 'Rename';

  /// The `Renamed` text.
  static const String renamed = 'Renamed';

  /// The `Enter a commit message first` text.
  static const String commitMessageMissing = 'Enter a commit message first';

  /// Why a file shown as a placeholder, its text unread, is never saved.
  static const String unreadableNotSaved =
      'Its text could not be read, so saving would overwrite it';

  /// The text shown in place of a file that could not be read.
  static const String fileNotLoaded = '// Error loading file\n';

  /// The step of setting localization up, shown while it runs.
  static const String settingUpLocalization = 'Setting up localization…';

  /// The step of wiring localization into the app widget, shown while it
  /// runs.
  static const String wiringApp = 'Wiring the app…';

  /// The button picking a file or folder in a dialog.
  static const String choose = 'Choose…';

  /// The command opening the caret's menu of actions.
  static const String showActions = 'Show Actions';

  /// The command showing a canvas or the UI at its actual size.
  static const String actualSize = 'Actual Size';

  /// The action downloading an Ollama model.
  static const String downloadModel = 'Download Model';

  /// The Flutter SDK, as a dependency source and a required tool.
  static const String flutterSdk = 'Flutter SDK';

  /// Why the analyzer could not read [path].
  static String cantAnalyze(String path) => "Can't analyze $path";

  /// Why a request to the project's analysis got no answer: it stopped,
  /// such as when the project closed.
  static const String analysisEnded = 'The analysis stopped before answering';

  /// Why a folder picked as a project failed to open.
  static const String notAFlutterProject =
      'make sure it is a valid Flutter project';

  /// What the app says when [action] failed, such as `load the project`,
  /// with the [reason] it failed: every failure reads alike.
  static String failed(String action, String reason) =>
      'Failed to $action: $reason';

  /// The `Inline` text.
  static const String inline = 'Inline';

  /// The tooltip of Inline, copying the code the project uses from the
  /// package [name] into [folder], relative to the project.
  static String inlineTooltip(String name, String folder) =>
      'Copy the code the project uses from $name into $folder, with its '
      'license, then remove the package';

  /// Where a move takes an entry dropped below the Explorer's rows.
  static const String theProjectFolder = 'the project folder';

  /// The step of moving [name] into [into].
  static String movingInto(String name, String into) =>
      'Moving $name into $into…';

  /// What moving the entry at [from] into [into] does, asked before it
  /// runs.
  static String moveConfirmation(String from, String into) =>
      'Moves $from into $into; every import, export and part naming a '
      'Dart file it moves follows it.';

  /// The action named in a failed move of [name].
  static String moveAction(String name) => 'move $name';

  /// The outcome of moving [name] into [into], [pointed] naming the files
  /// pointed at it, if any.
  static String movedInto(String name, String into, String? pointed) =>
      'Moved $name into $into${pointed == null ? '' : ', pointing $pointed at it'}';

  /// How many files, [files] counted in the user's locale, use a package.
  static String usedIn(String files) => 'Used in $files';

  /// The tooltip of a fix button telling it takes [count] checked
  /// strings, [count] written in the user's locale.
  static String appliesToStrings(String count) =>
      'Checked strings it takes: $count';

  /// The `Format File` text.
  static const String formatFile = 'Format File';

  /// The platform named [name], marked as not configured unless the
  /// project [configured] it.
  static String platformLabel(String name, {required bool configured}) =>
      configured ? name : '$name (not configured)';

  /// Why the previews failed when their host stopped by itself.
  static const String previewHostStopped = 'The preview host stopped.';

  /// Opening a file, or a place in it, in FIDE's editor.
  static const String openInFide = 'Open in FIDE';

  /// Why a file whose text couldn't be read is not formatted nor edited.
  static const String unreadableNotEdited =
      'Its text could not be read, so it is not edited';

  /// The task failing to write previews, as `Failed to …` says it.
  static const String generatePreviewsTask = 'generate previews';

  /// The task failing to write a preview's size, as `Failed to …` says it.
  static const String fixPreviewSizeTask = 'fix the preview size';

  /// Why previews were not written: the file changed while they were
  /// generated from it.
  static const String previewFileChanged =
      'The file changed while its previews were generated: try again';

  /// Why a change planned across files wrote nothing: [name] was edited
  /// while it was planned.
  static String editedMeanwhile(String name) =>
      '$name was edited meanwhile, so nothing was changed';

  /// Why [command] failed when it says nothing: the [code] it exited with.
  static String commandExited(String command, int code) =>
      '$command exited with code $code';

  /// Opening a file in the app the system opens its type with.
  static const String openInDefaultApp = 'Open in Default App';

  /// Showing a file in the Explorer tab's tree.
  static const String revealInFideExplorer = 'Reveal in FIDE Explorer';

  /// Showing a file in the Organized tab's tree.
  static const String revealInFideOrganized = 'Reveal in FIDE Organized';

  /// Showing a file's findings in the Analyzer tab.
  static const String revealInFideAnalyzer = 'Reveal in FIDE Analyzer';

  /// Showing a file in the system's file manager, whose name follows.
  static const String revealIn = 'Reveal in';

  /// The `Copy` text: the tooltip of the button opening a file's copies.
  static const String copy = 'Copy';

  /// The `Copy List` text: a button copying a dialog's findings.
  static const String copyList = 'Copy List';

  /// The `Best practice` heading of a quality issue.
  static const String bestPractice = 'Best practice';

  /// The `Findings` heading of a quality issue.
  static const String findings = 'Findings';

  /// The `Fixes FIDE offers` heading of a quality issue's shared text.
  static const String fixesFideOffers = 'Fixes FIDE offers';

  /// Copying a file's absolute path.
  static const String copyFullPath = 'Copy Full Path';

  /// Copying a file's path within the project.
  static const String copyRelativePath = 'Copy Relative Path';

  /// Copying a file's name.
  static const String copyName = 'Copy Name';

  /// Copying the text a message bar shows.
  static const String copyMessage = 'Copy Message';

  /// Told once a file's absolute path is copied.
  static const String fullPathCopied = 'Full path copied to clipboard';

  /// Told once a file's path within the project is copied.
  static const String relativePathCopied = 'Relative path copied to clipboard';

  /// Told once a file's name is copied.
  static const String nameCopied = 'Name copied to clipboard';

  /// The action failing to open a file, as `Failed to open …` says it.
  static const String openVerb = 'open';

  /// The action failing to reveal a file, as `Failed to reveal …` says it.
  static const String revealVerb = 'reveal';

  /// The tooltip of an unchecked checkbox picking an entry of a list.
  static const String select = 'Select';

  /// The tooltip of a checked checkbox picking an entry of a list.
  static const String unselect = 'Unselect';

  /// The `Commit` button's label.
  static const String commit = 'Commit';

  /// The `Amend` button's label.
  static const String amend = 'Amend';

  /// The commit message field's hint.
  static const String commitMessageHint = 'Enter commit message…';

  /// The commit message field's hint while the AI writes the message.
  static const String commitMessageWritingHint =
      'Writing commit message… Esc to stop';

  /// The tooltip of the button the AI writes the commit message with.
  static const String writeCommitMessage = 'Write Commit Message';

  /// Start of the message shown when the AI commit message fails.
  static const String aiCommitMessageFailed = 'AI commit message: ';

  /// The AI's reply when the model answered nothing.
  static const String aiNoSuggestion = 'No suggestion available';

  /// Start of a line telling why something failed: the AI's reply, a
  /// failed agent tool's result, a new-project step that threw.
  static const String errorPrefix = 'Error: ';

  /// The AI's note that a model can't edit files, after its name.
  static const String aiCannotCallTools =
      " can't call tools, so it can only suggest changes. "
      'Pick one of the models under the prompt to let it edit files.';

  /// The AI's progress note while fCheck analyzes the project.
  static const String aiAnalyzingProject =
      '🔍 Analyzing the project with fcheck…';

  /// The `Resolve the merge conflicts before committing: stage each file once it is resolved` text.
  static const String resolveConflictsBeforeCommit =
      'Resolve the merge conflicts before committing: stage each file once it is resolved';

  /// The `Review` text.
  static const String review = 'Review';

  /// The `Run` text.
  static const String run = 'Run';

  /// The left panel's tab launching and debugging the app.
  static const String runAndDebug = 'Run & Debug';

  /// What the Call Stack and Variables panes show while the app debugged
  /// runs.
  static const String debugNotPaused = 'Pause the app to see its state';

  /// What the Breakpoints pane shows without any.
  static const String noBreakpoints =
      'No breakpoints: click a line number to add one';

  /// What the Watch pane shows without any expression.
  static const String noWatchExpressions = 'No watch expressions';

  /// The Watch pane's placeholder for a new expression.
  static const String addWatchExpression = 'Add Expression…';

  /// What the bottom panel's Output shows before any build or run.
  static const String noRunOutput =
      'No output yet: build or run the app from Run & Debug';

  /// The widget inspector's toggle of the app's select mode, where a tap
  /// picks the widget under it.
  static const String selectWidgetMode = 'Select Widget Mode';

  /// What the Widgets pane shows while it reads the app's widgets.
  static const String inspectorReading = 'Reading the app\'s widgets…';

  /// What the Widgets pane shows when the app shows no widget the
  /// project's code creates.
  static const String inspectorNoWidgets = 'No widget of the project shown yet';

  /// What the Widgets pane shows when its filter matches no widget.
  static const String inspectorNoMatch = 'No widget matches';

  /// What the Widget Details pane shows before a widget is picked.
  static const String inspectorNoPick =
      'Pick a widget in the tree, in the app (Select Widget Mode) or with '
      'the caret on the line creating it';

  /// What the Widget Details pane shows while it reads a widget's
  /// properties.
  static const String inspectorReadingDetails = 'Reading the widget…';

  /// A widget of class [type] drawing [text], on one line.
  static String widgetWithText(String type, String text) =>
      '$type "${text.replaceAll('\n', ' ')}"';

  /// An unbounded size or constraint.
  static const String unbounded = '∞';

  /// A widget's size in logical pixels.
  static String widgetSize(String width, String height) => '$width × $height';

  /// The share of its `Row` or `Column`'s room a widget takes, and how it
  /// fills it.
  static String widgetFlex(int factor, String fit) => 'flex $factor, $fit';

  /// The Run menu's item adding or removing a breakpoint at the caret.
  static const String toggleBreakpoint = 'Toggle Breakpoint';

  /// Why the debugged app paused: a breakpoint.
  static const String debugPausedOnBreakpoint = 'Paused on breakpoint';

  /// Why the debugged app paused: an exception nothing caught.
  static const String debugPausedOnException = 'Paused on exception';

  /// Why the debugged app paused: the user paused it.
  static const String debugPaused = 'Paused';

  /// A paused stack's frame where an asynchronous call was awaited.
  static const String debugAsyncGap = '<asynchronous gap>';

  /// The title bar's Play tooltip: what pressing it does on [platform].
  static String startDebuggingOn(String platform) =>
      'Start Debugging on $platform';

  /// The Play tooltip's state when no problem is known.
  static const String debugReady = 'Ready: no known problem';

  /// The Play tooltip's state while the debug run starts.
  static const String debugStarting = 'Starting the app in debug mode…';

  /// Why [platform] can't build when the project lacks its folder: in
  /// the Play tooltip and the Run & Debug tab's warning.
  static String debugPlatformMissing(String platform) =>
      'The project has no $platform folder';

  /// The Play tooltip's state when the last build failed.
  static const String debugLastBuildFailed = 'The last build failed';

  /// The Play tooltip's state when `dart analyze` found [errors].
  static String debugAnalyzeErrors(String errors) =>
      'dart analyze found $errors';

  /// The Play tooltip's advice when the platform picked can't be debugged.
  static const String debugPickAnotherPlatform =
      'Pick another platform in Run & Debug';

  /// The `Run 'flutter pub get' to resolve the dependencies and write 'pubspec.lock'; commit it so every build uses the same package versions.` text.
  static const String lockFileGuidance =
      'Run `flutter pub get` to resolve the dependencies and write `pubspec.lock`; commit it so every build uses the same package versions.';

  /// The `runs pod deintegrate and deletes the Podfiles, Pods folders and CocoaPods xcconfig includes of the iOS and macOS projects, once every plugin supports Swift Package Manager` text.
  static const String removeCocoaPodsPurpose =
      'runs pod deintegrate and deletes the Podfiles, Pods folders and CocoaPods xcconfig includes of the iOS and macOS projects, once every plugin supports Swift Package Manager';

  /// The `Save` text.
  static const String save = 'Save';

  /// The `Settings` text.
  static const String settings = 'Settings';

  /// The `Size` text: a label naming a size.
  static const String size = 'Size';

  /// The `Share Strings` text.
  static const String shareStrings = 'Share Strings';

  /// The `sorts the members of widget and State classes, and the imports, of every file in the order fCheck checks` text.
  static const String sortMembersPurpose =
      'sorts the members of widget and State classes, and the imports, of every file in the order fCheck checks';

  /// The `Starting the previews: the first start compiles the project` text.
  static const String previewsStarting =
      'Starting the previews: the first start compiles the project';

  /// The `Still on CocoaPods` text.
  static const String stillOnCocoapods = 'Still on CocoaPods';

  /// The tooltip of the debug toolbar's button stopping the app debugged.
  static const String stop = 'Stop';

  /// Closes a console run or an AI reply the user stopped.
  static const String stopped = '⏹ Stopped';

  /// The `Strings written in several places: name each once, so the copies can't drift apart.` text.
  static const String repeatedTexts =
      'Strings written in several places: name each once, so the copies can\'t drift apart.';

  /// The `Tests completed successfully` text.
  static const String testsCompletedSuccessfully =
      'Tests completed successfully';

  /// The `Text` text.
  static const String text = 'Text';

  /// The `Text needs 4.5:1 against what it is drawn on, large text and icons 3:1, in every theme the app renders. A color or background the code doesn't spell out is not judged.` text.
  static const String contrastRule =
      'Text needs 4.5:1 against what it is drawn on, large text and icons 3:1, in every theme the app renders. A color or background the code doesn\'t spell out is not judged.';

  /// The `: the model may be too large for the memory free, or the prompt too long` text.
  static const String aiSlowHint =
      ': the model may be too large for the memory free, or the prompt too long';

  /// The `This Flutter/Dart build failed. Find the root cause of each error and show the code changes that fix it, naming the file each change belongs to.` text.
  static const String aiFixBuildInstruction =
      'This Flutter/Dart build failed. Find the root cause of each error and show the code changes that fix it, naming the file each change belongs to.';

  /// The `translates the missing, empty or untranslated ARB keys of every language` text.
  static const String translateKeysPurpose =
      'translates the missing, empty or untranslated ARB keys of every language';

  /// The `Unlayered` text.
  static const String unlayered = 'Unlayered';

  /// The `We could not tell how these are used: check each one and pick its fix.` text.
  static const String unknownStringsExplanation =
      'We could not tell how these are used: check each one and pick its fix.';

  /// The `We think the code compares or looks these up; translating them would break it, so they should be constants.` text.
  static const String dataStringsExplanation =
      'We think the code compares or looks these up; translating them would break it, so they should be constants.';

  /// The `We think these are shown only inside another message; translate the whole message instead, one per caller.` text.
  static const String fragmentStringsExplanation =
      'We think these are shown only inside another message; translate the whole message instead, one per caller.';

  /// The `Wrap Lines` text: the toggle wrapping long lines instead of
  /// scrolling them sideways.
  static const String wrapLines = 'Wrap Lines';

  /// The `Write the one-line git commit message of the changes summarized below.` text.
  static const String aiCommitInstruction =
      'Write the one-line git commit message of the changes summarized below.';

  /// The `You are a Flutter/Dart expert answering questions. Answer directly and concisely. Only when the question is about this project's code, look it up first with the tools you are given, which read it; never change files. For a question about the whole project, list its folders first, then search for words taken from the question or from the names you listed, never words you guess. Finish with the answer itself, never a plan or what you will do next. State only what you checked in the files, and never think aloud or correct yourself in the answer. Earlier messages may be out of date: before saying what the project contains, look it up with the tools, and never report changes made in earlier turns as if they were made now. Paths are relative to the project root.` text.
  static const String aiAnswerSystem =
      'You are a Flutter/Dart expert answering questions. Answer directly and concisely. Only when the question is about this project\'s code, look it up first with the tools you are given, which read it; never change files. For a question about the whole project, list its folders first, then search for words taken from the question or from the names you listed, never words you guess. Finish with the answer itself, never a plan or what you will do next. State only what you checked in the files, and never think aloud or correct yourself in the answer. Earlier messages may be out of date: before saying what the project contains, look it up with the tools, and never report changes made in earlier turns as if they were made now. Paths are relative to the project root.';

  /// The `Your reply was empty: answer the question now from what the tools returned.` text.
  static const String aiEmptyReply =
      'Your reply was empty: answer the question now from what the tools returned.';

  /// The `You are out of steps: answer the question now from the files you have read. Call no more tools, and claim nothing about files you did not read.` text.
  static const String aiOutOfSteps =
      'You are out of steps: answer the question now from the files you have read. Call no more tools, and claim nothing about files you did not read.';

  /// The `You fix broken Flutter/Dart builds by editing the project with the tools you are given. Read each file before you change it, make the smallest change that fixes the root cause, then call check_build. Repeat until the build succeeds, then reply with a short summary of what you changed. Paths are relative to the project root.` text.
  static const String aiFixBuildSystem =
      'You fix broken Flutter/Dart builds by editing the project with the tools you are given. Read each file before you change it, make the smallest change that fixes the root cause, then call check_build. Repeat until the build succeeds, then reply with a short summary of what you changed. Paths are relative to the project root.';

  /// The `Zoom In` text.
  static const String zoomIn = 'Zoom In';

  /// The `Zoom Out` text.
  static const String zoomOut = 'Zoom Out';

  /// The `Built alike except for one setting: pick the right value and remove the difference.` text.
  static const String driftedSettings =
      'Built alike except for one setting: pick the right value and remove the difference.';

  /// The `Built with the same settings in several files: one shared widget should build it.` text.
  static const String sameSettings =
      'Built with the same settings in several files: one shared widget should build it.';

  /// The `Checks the project for compile errors and returns them, or says the build succeeded.` text.
  static const String checkBuildTool =
      'Checks the project for compile errors and returns them, or says the build succeeded.';

  /// The `Decide which value is right, then make every place use it and share it (a shared widget or a design token) so they no longer differ; keep what each place must show.` text.
  static const String aiFixDrift =
      'Decide which value is right, then make every place use it and share it (a shared widget or a design token) so they no longer differ; keep what each place must show.';

  /// The `Delete` text.
  static const String delete = 'Delete';

  /// The `Every dependency constraint in pubspec.yaml rises to its latest resolvable version, then flutter pub get runs. Packages still on CocoaPods afterwards need a replacement.` text.
  static const String upgradePackagesConfirm =
      'Every dependency constraint in pubspec.yaml rises to its latest resolvable version, then flutter pub get runs. Packages still on CocoaPods afterwards need a replacement.';

  /// The `Every use passes the same value: make it the default, in the widget, a helper or the theme.` text.
  static const String sameValueEverywhere =
      'Every use passes the same value: make it the default, in the widget, a helper or the theme.';

  /// The `Extract one shared widget under lib/widgets/ building it with these settings, and use it in every place.` text.
  static const String aiExtractSharedWidget =
      'Extract one shared widget under lib/widgets/ building it with these settings, and use it in every place.';

  /// The `File relative to the project root` text.
  static const String toolPathParameter = 'File relative to the project root';

  /// The `Finds the lines of the project files holding a text, whatever its case, as path:line: text. Plain text, not a pattern. Faster than reading files to find where something is.` text.
  static const String searchTool =
      'Finds the lines of the project files holding a text, whatever its case, as path:line: text. Plain text, not a pattern. Faster than reading files to find where something is.';

  /// The `Make this value the default, in the widget for a project widget or in the app theme for a Flutter one, and remove it from every place.` text.
  static const String aiMakeDefault =
      'Make this value the default, in the widget for a project widget or in the app theme for a Flutter one, and remove it from every place.';

  /// The `No automatic fix: its code can't move to a shared widget as written (a private name, a generic type, a default the widget would change, or a slot taking only this widget, such as an appBar).` text.
  static const String sameSettingsNoFix =
      'No automatic fix: its code can\'t move to a shared widget as written (a private name, a generic type, a default the widget would change, or a slot taking only this widget, such as an appBar).';

  /// The `Project folder to run it in, such as ios; the root by default` text.
  static const String toolFolderParameter =
      'Project folder to run it in, such as ios; the root by default';

  /// The `Renames or moves a project file or folder, and points every import, export and part naming a Dart file it moves at its new path, in lib and test alike. Use it to rename a file: never write a copy, and never edit those imports yourself.` text.
  static const String renameFileTool =
      'Renames or moves a project file or folder, and points every import, export and part naming a Dart file it moves at its new path, in lib and test alike. Use it to rename a file: never write a copy, and never edit those imports yourself.';

  /// The `Renames a class, function, method, field or variable …` text.
  static const String renameSymbolTool =
      'Renames a class, enum, function, method, field or variable and every use of it across lib and test, resolved by the Dart analyzer, checked to compile: one call does the whole rename, so never use replace_in_file for it, nor read the files first. Not for files: use rename_file.';

  /// The `Replaces text that occurs exactly once in a project file, or every occurrence with replace_all. Prefer it to write_file for small fixes. Answers with the lines it changed.` text.
  static const String replaceInFileTool =
      'Replaces text that occurs exactly once in a project file, or every occurrence with replace_all. Prefer it to write_file for small fixes. Answers with the lines it changed.';

  /// The `Tells how much of a package the project uses: …` text.
  static const String packageUsageTool =
      'Tells how much of a package the project uses: the files importing it, the names they use and where, and how many of the package\'s lines those names reach. Use it for any question about how much a package is used, or whether it could be replaced or rewritten.';

  /// The `Tells where the project's Dart code declares a name: …` text.
  static const String findDeclarationTool =
      'Tells where the project\'s Dart code declares a name: each file and lines of its declaration, what it is and its first line. Use it to find where a class, function or member is defined; search finds every file using it instead.';

  /// The `Reads every declaration of the project's Dart code: …` text.
  static const String projectDeclarationsTool =
      'Reads every declaration of the project\'s Dart code at once: how many of a kind there are, then those with the longest names and those with the most lines, each with its file and line. Use it for any question about the code as a whole, such as the longest function name, the biggest class or how many widgets there are, instead of reading files one by one.';

  /// The `Lists the declarations of a Dart file: …` text.
  static const String outlineFileTool =
      'Lists the declarations of a Dart file: its classes, functions and their members, each with the lines it spans. Call it before reading a long file, then read only the part you need with read_file and start_line.';

  /// The `Lists where the project uses a declaration: …` text.
  static const String findReferencesTool =
      'Lists where the project uses a class, function, method or field, resolved by the Dart analyzer: each use with its file, line and the declaration holding it. Use it for who calls or uses something, what a change to it would affect, or whether it is used at all; search matches text instead, other names alike.';

  /// The `Lists what dart analyze finds in a file or folder: …` text.
  static const String diagnosticsTool =
      'Lists what dart analyze finds in a project file or folder: its errors, warnings and lints, each with its line and code. Use it for what is wrong with some code or why it does not compile.';

  /// The `Tells what changed in a file or folder: …` text.
  static const String gitChangesTool =
      'Tells what changed in a project file or folder: its last commits, the files changed since the last commit, and their diff. Use it for what was changed recently, what a change did, or why something broke since it last worked.';

  /// The `Runs flutter test on a test file or folder: …` text.
  static const String runTestsTool =
      'Runs flutter test on a test file or folder and returns whether the tests pass, or each failure with its stack trace. Use it when the request is about tests or behavior, to check the change works, not only compiles.';

  /// The `File or folder relative to the project root, or "." for the whole project` text.
  static const String toolScopeParameter =
      'File or folder relative to the project root, or "." for the whole project';

  /// The `Returns the content of a project file; a long one in parts, saying how to read on.` text.
  static const String readFileTool =
      'Returns the content of a project file; a long one in parts, saying how to read on.';

  /// The `Splitting` text.
  static const String splitting = 'Splitting';

  // The Packages tab's Disk Usage pane.

  /// The Disk Usage pane's title.
  static const String diskUsage = 'Disk Usage';

  /// The group of the open project's folders.
  static const String thisProject = 'This Project';

  /// The group of the folders every project shares.
  static const String sharedByEveryProject = 'Shared by Every Project';

  /// Shown while a group's folders are measured.
  static const String measuring = 'Measuring…';

  /// What Disk Usage failed to do.
  static const String measureDiskUsage = 'measure the disk usage';

  /// The row of the files directly in the project folder.
  static const String filesInProjectFolder = 'Files in the project folder';

  /// Why a folder builds or `pub get` write can go.
  static const String regeneratedFolderNote =
      'Written by builds and pub get: Clean deletes it, the next build '
      'writes it again';

  /// The Dart SDK's row.
  static const String dartSdk = 'Dart SDK';

  /// Why the Dart SDK adds nothing to the total.
  static const String dartSdkNote =
      'Bundled in the Flutter SDK, so counted in its size';

  /// The pub cache's row.
  static const String pubCache = 'Pub cache';

  /// What the pub cache holds.
  static const String pubCacheNote =
      'Every package version any project resolved, shared by every project';

  /// The Dart analysis server's cache's row.
  static const String analysisCache = 'Analysis cache';

  /// What the analysis cache is, and why nothing cleans it.
  static const String analysisCacheNote =
      "The Dart analysis server's cache, shared by FIDE and your editors; "
      'the server prunes it itself';

  /// The button deleting what builds write.
  static const String clean = 'Clean';

  /// The tooltip of [clean] on a disk usage row.
  static const String cleanTooltip =
      'Delete build/ and .dart_tool/ (flutter clean); the next build '
      'writes them again';

  /// The button pruning the pub cache.
  static const String removeUnused = 'Remove Unused';

  /// The title of the task pruning the pub cache.
  static const String removeUnusedPackages = 'Remove Unused Packages';

  /// What [removeUnused] failed to do.
  static const String removeTheUnusedPackages = 'remove the unused packages';

  /// The tooltip of [removeUnused].
  static const String removeUnusedTooltip =
      'Delete the package versions no project uses (dart pub cache gc)';

  /// The step pruning the pub cache.
  static const String runningPubCacheGc = 'Running dart pub cache gc…';

  /// The share of the pub cache no project uses, [size] as read.
  static String unusedFact(String size) => '$size unused';

  /// The confirmation of [removeUnused], freeing [size], keeping the
  /// packages of [projects], as counted.
  static String removeUnusedQuestion(String size, String projects) =>
      'Free $size by deleting the package versions none of the $projects '
      "pub knows of uses (dart pub cache gc)? A project pub doesn't know "
      'of gets its packages again at its next pub get.';

  /// The outcome of [removeUnused] when what it freed is unknown.
  static const String unusedPackagesRemoved = 'Removed the unused packages';

  /// The outcome of [removeUnused], having freed [size].
  static String freed(String size) => 'Freed $size';

  // Nouns counted with `LocaleNumber.count`, which adds the plural `s`.

  /// The `call` noun, as counted: `1 call`.
  static const String callNoun = 'call';

  /// The `class` noun, as counted: `1 class`.
  static const String classNoun = 'class';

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

  /// A thing to look at that asks nothing, counted.
  static const String noteNoun = 'note';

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

  /// The places calling a declaration, as the Info tab lists them.
  static const String callers = 'Callers';

  /// The outline's action listing a declaration's [callers].
  static const String showCallers = 'Show Callers';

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
}
