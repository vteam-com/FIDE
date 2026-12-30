// ignore: fcheck_hardcoded_strings

part of 'app_strings.dart';

/// Text of the project's quality: the overview, its issues and checks, their
/// guidance and the quick fixes.
class QualityStrings {
  QualityStrings._();

  /// The `Remove Dead Parameters` text.
  static const String removeDeadParameters = 'Remove Dead Parameters';

  /// The `Remove Parameter` text: removing one dead parameter.
  static const String removeParameter = 'Remove Parameter';

  /// The step a finding's own fix is at while it writes.
  static const String applyingTheFix = 'Applying the fix…';

  /// The Info tab's section listing the quality issues found on the
  /// editor caret's line.
  static const String onThisLine = 'On This Line';

  /// The `All checks pass` text: the overview's verdict on a project
  /// whose quality needs nothing.
  static const String allChecksPass = 'All checks pass';

  /// The `At a glance` text: the overview's plain facts about the code.
  static const String atAGlance = 'At a glance';

  /// The `Needs attention` text: the overview's verdict on a project
  /// whose quality asks the user to act.
  static const String needsAttention = 'Needs attention';

  /// The `fCheck` check, named as the analyzer is.
  static const String fCheck = 'fCheck';

  /// The `Lints` heading: the hints of `dart analyze`.
  static const String lints = 'Lints';

  /// The `Actions` heading: what is left to do beside the code's problems.
  static const String actions = 'Actions';

  /// The `Project setup` check: the lock file, SDKs, lint rules and files.
  static const String projectSetup = 'Project setup';

  /// The `Package health` measure: the packages at risk, weak or unused.
  static const String packageHealth = 'Package health';

  /// The `No errors, warnings or lints` text: `dart analyze` found nothing.
  static const String nothingFromDartAnalyze = 'No errors, warnings or lints';

  /// The `Lock file, SDKs, lint rules and file sizes` text: what the
  /// project setup check looks at.
  static const String setupChecked =
      'Lock file, SDKs, lint rules and file sizes';

  /// The `No parameter always given the same value` text.
  static const String noDeadParameters =
      'No parameter always given the same value';

  /// The `None at risk, weak or unused` text, of the packages.
  static const String noUnsoundPackages = 'None at risk, weak or unused';

  /// The `Checks` heading, while some are to come or did not run.
  static const String checksHeading = 'Checks';

  /// The `checking…` text, after the name of a check still to come.
  static const String checkingNow = 'checking…';

  /// The `did not run` text, after the name of a check that failed.
  static const String didNotRun = 'did not run';

  /// The `checks` label, under how many of them are done.
  static const String checks = 'checks';

  /// The `Checking…` headline, until every check has ended: no longer than
  /// the verdicts replacing it, so the checks under it don't move.
  static const String checking = 'Checking…';

  /// The `Results join as each check ends` text, under that headline.
  static const String resultsJoin = 'Results join as each check ends';

  /// The `Checking again…` text, while checks run again.
  static const String checkingAgain = 'Checking again…';

  /// The `{count} checks done` text, once they all are.
  static String checksDone(String count) => '$count $checks done';

  /// The `Worth a look` text: the overview's issues and measures asking
  /// the user to act.
  static const String worthALook = 'Worth a look';

  /// The `Platforms` text.
  static const String platforms = 'Platforms';

  /// What leads from a value before a change to the value after it, such
  /// as the quality score after a fix: `82% → 87%`.
  static const String becomes = '→';

  /// What the architecture views say when no Dart file imports another.
  static const String noImports = 'No Dart files import one another yet';

  /// The `Every fCheck analyzer at 100%, nothing from dart analyze nor the color contrast check` text.
  static const String qualityAllClear =
      'Every fCheck analyzer at 100%, nothing from dart analyze nor the color contrast check';

  /// The `Localize` text.
  static const String localize = 'Localize';

  /// The `localizes the hardcoded strings users read that are passed, where no BuildContext is, to a widget's String field, by making the field a lookup function the widget calls with its context` text.
  static const String passLookupPurpose =
      'localizes the hardcoded strings users read that are passed, where no BuildContext is, to a widget\'s String field, by making the field a lookup function the widget calls with its context';

  /// The `Nothing left to fix` text: a quick fix found nothing to change.
  static const String nothingLeftToFix = 'Nothing left to fix';

  /// The `Adding the recommended lint rules…` text: Add Lint Rules' first
  /// step.
  static const String addingLintRules = 'Adding the recommended lint rules…';

  /// The `Applying dart fix…` text: Add Lint Rules fixing what the rules
  /// report.
  static const String applyingDartFixes = 'Applying dart fix…';

  /// The `Running dart analyze…` text: Apply Dart Fixes' first and last
  /// step.
  static const String runningDartAnalyze = 'Running dart analyze…';

  /// The `Completing what dart fix skipped…` text: Apply Dart Fixes' step
  /// finishing the migrations dart fix leaves half done.
  static const String completingDartFixes = 'Completing what dart fix skipped…';

  /// The `Pinning {packages}…` text: Apply Dart Fixes' step pinning the
  /// packages dart fix added with any.
  static String pinningPackages(String packages) => 'Pinning $packages…';

  /// The `Not applied, every file is as it was: dart fix would leave
  /// {errors} more, such as {first}` text, given its values.
  static String dartFixWouldAddErrors(String errors, String first) =>
      'Not applied, every file is as it was: dart fix would leave $errors '
      'more, such as $first';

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

  /// The `moves each widget's State beside its widget, in its file, removes from the tests every statement reaching into it, with the tests left empty and the imports no longer used, and makes it private when no other file of the app names it` text.
  static const String fixStatesPurpose =
      'moves each widget\'s State beside its widget, in its file, removes from the tests every statement reaching into it, with the tests left empty and the imports no longer used, and makes it private when no other file of the app names it';

  /// The `moves the hardcoded strings users read into the ARB files and looks them up through the generated class` text.
  static const String localizeStringsPurpose =
      'moves the hardcoded strings users read into the ARB files and looks them up through the generated class';

  /// The `moves translations written by hand in the generated localizations classes into the ARB files, once` text.
  static const String migrateToArbPurpose =
      'moves translations written by hand in the generated localizations classes into the ARB files, once';

  /// The `Not judged` text.
  static const String notJudged = 'Not judged';

  /// The `raises every dependency constraint in pubspec.yaml to its latest resolvable version and runs flutter pub get` text.
  static const String upgradePackagesPurpose =
      'raises every dependency constraint in pubspec.yaml to its latest resolvable version and runs flutter pub get';

  /// The `removes the parameters every call gives the same value, …` text.
  static const String removeDeadParametersPurpose =
      'removes the parameters every call gives the same value, writing that value where the function reads it, and the arguments the calls pass them';

  /// The `deletes the files nothing reaches, with the tests testing only them, and removes the classes, functions, methods and local variables nothing uses, with the imports only they used` text.
  static const String removeDeadCodePurpose =
      'deletes the files nothing reaches, with the tests testing only them, and removes the classes, functions, methods, fields and variables nothing uses, with the imports only they used, the labels nothing jumps to and the statements nothing reaches';

  /// The `removes the ARB keys the code never uses from every ARB file, with their metadata, and regenerates the classes` text.
  static const String removeUnusedKeysPurpose =
      'removes the ARB keys the code never uses from every ARB file, with their metadata, and regenerates the classes';

  /// The `Best practice` heading of a quality issue.
  static const String bestPractice = 'Best practice';

  /// The `Findings` heading of a quality issue.
  static const String findings = 'Findings';

  /// The `Fixes FIDE offers` heading of a quality issue's shared text.
  static const String fixesFideOffers = 'Fixes FIDE offers';

  /// The `Review` text.
  static const String review = 'Review';

  /// The `runs pod deintegrate and deletes the Podfiles, Pods folders and CocoaPods xcconfig includes of the iOS and macOS projects, once every plugin supports Swift Package Manager` text.
  static const String removeCocoaPodsPurpose =
      'runs pod deintegrate and deletes the Podfiles, Pods folders and CocoaPods xcconfig includes of the iOS and macOS projects, once every plugin supports Swift Package Manager';

  /// The `sorts the members of widget and State classes, and the imports, of every file in the order fCheck checks` text.
  static const String sortMembersPurpose =
      'sorts the members of widget and State classes, and the imports, of every file in the order fCheck checks';

  /// The `Text needs 4.5:1 against what it is drawn on, large text and icons 3:1, in every theme the app renders. A color or background the code doesn't spell out is not judged.` text.
  static const String contrastRule =
      'Text needs 4.5:1 against what it is drawn on, large text and icons 3:1, in every theme the app renders. A color or background the code doesn\'t spell out is not judged.';

  /// The `translates the missing, empty or untranslated ARB keys of every language` text.
  static const String translateKeysPurpose =
      'translates the missing, empty or untranslated ARB keys of every language';

  /// The `Unlayered` text.
  static const String unlayered = 'Unlayered';

  /// The `Splitting` text.
  static const String splitting = 'Splitting';

  /// Why Split Classes refuses [file]: it has [errors], counted, the
  /// [first] of them shown.
  static String splitFileHasErrors(String file, String errors, String first) =>
      '$file has $errors; fix them, or run `flutter pub get`, and try '
      'again:\n$first';

  /// Why Fix States changes nothing: every State is in place already.
  static const String statesInPlaceAlready =
      'Its widgets\' States are beside them already, and private unless '
      'other files use them';

  /// Why Split Classes changes nothing: one public class is left.
  static const String fileHasOnePublicClass =
      'The file already has one public class';

  /// Why Split Classes doesn't move the class [name]: [reason].
  static String cantMoveClass(String name, String reason) =>
      "Can't move $name: $reason";

  /// Why a widget can't move alone: other files use its [state], which
  /// goes with it.
  static String stateGoesWithIt(String state) =>
      'other files use its State, $state, which goes with it; move the two '
      'together';

  /// Why Fix States can't make the State [name] private: its library
  /// declares [privateName] already.
  static String cantMakePrivate(String name, String privateName) =>
      "Can't make $name private: the library has a $privateName already";

  /// Why Split Classes can't read the file at [path]: its library doesn't
  /// resolve.
  static String cantAnalyzeRunPubGet(String path) =>
      '${EditorStrings.cantAnalyze(path)}; run `flutter pub get` first';

  /// Why Fix States can't clean a test: at [where], `file:line`, it
  /// reaches into [state] outside a test.
  static String reachesIntoState(String where, String state) =>
      '$where reaches into $state outside a test; check its widget there '
      'instead first';

  /// The architecture view's file layers drawn top down.
  static const String fileLayersTopDown = 'File layers, top down';

  /// The architecture view's file layers drawn left to right.
  static const String fileLayersLeftToRight = 'File layers, left to right';

  /// The architecture view's folder layers.
  static const String folderLayers =
      'Folder layers: folders nested as in the project, upward imports '
      'flagged';

  /// The architecture view's warning when the files have import cycles.
  static const String importCyclesUnlayered =
      'Import cycles: fCheck could not layer the files';

  /// The hint of the architecture view's Find File box.
  static const String findFileHint = 'Find file…';

  /// The architecture view's toggle drawing every import.
  static const String showEveryImport = 'Show Every Import';

  /// The hint under an issue's findings.
  static const String tapFindingToOpen =
      'Tap a finding to open it in the editor.';

  /// The architecture graph's layer number [layer].
  static String layerNumber(Object? layer) => 'Layer $layer';

  /// The files a file imports.
  static const String imports = 'Imports';

  /// The files importing a file.
  static const String importedBy = 'Imported by';

  /// How many findings a fix ended: [fixed] of [total].
  static String fixedOf(String fixed, String total) => '$fixed of $total fixed';

  /// The outcome of the fix [label] finding nothing to do.
  static String nothingToDo(String label) => '$label: nothing to do';

  /// The `Rewriting the master image…` text.
  static const String rewritingTheMasterImage = 'Rewriting the master image…';

  /// The `Master image: {error}` text, given its values.
  static String masterImageError(String error) => 'Master image: $error';

  /// Why Fix App Icons can't read the master image at [path]: [error].
  static String cantReadMaster(String path, String error) =>
      'Cannot read $path: $error';

  /// Why Fix App Icons refuses the master at [path]: it is no image.
  static String masterIsNoImage(String path) =>
      '$path is not an image FIDE can read';

  /// Why Fix App Icons can't set the Linux window's icon in [path]: the
  /// [code] to add there by hand.
  static String linuxIconByHand(String path, String code) =>
      'Could not find where the window is set up in $path; add the icon '
      'there by hand:\n$code';

  /// The `Writing the {platformLabel} icons…` text, given its values.
  static String writingThePlatformLabelIcons(String platformLabel) =>
      'Writing the $platformLabel icons…';

  /// The `Wrote {files}` text, given its values.
  static String wroteFiles(String files) => 'Wrote $files';

  /// The checks of the project's setup: its lock file, SDKs, lints and
  /// large files.
  static const String healthChecks = 'Health checks';

  /// The `{title} did not run` text, given its values.
  static String titleDidNotRun(String title) => '$title did not run';

  /// The `Reading the colors of lib…` text.
  static const String readingTheColorsOfLib = 'Reading the colors of lib…';

  /// The `Contrast` text.
  static const String contrast = 'Contrast';

  /// The `Elements judged` text.
  static const String elementsJudged = 'Elements judged';

  /// The `{whereCount} of {judgedCount} read` text, given its values.
  static String whereCountOfJudgedCountRead(
    String whereCount,
    String judgedCount,
  ) => '$whereCount of $judgedCount read';

  /// The `Contrast ratios` text.
  static const String contrastRatios = 'Contrast ratios';

  /// The `The code of lib writes no color.` text.
  static const String theCodeOfLibWrites = 'The code of lib writes no color.';

  /// The `The code of lib writes {colors} {times}, the most used fi…` text, given its values.
  static String theCodeOfLibWritesColors(String colors, String times) =>
      'The code of lib writes $colors $times, the most used first, '
      'each in every theme the app renders.';

  /// The `Most used first` text.
  static const String mostUsedFirst = 'Most used first';

  /// The `{origin}; the code sets {roles}.` text, given its values.
  static String originTheCodeSetsRoles(String origin, String roles) =>
      '$origin; the code sets $roles.';

  /// The `Roles` text.
  static const String roles = 'Roles';

  /// The `No color could be judged` text.
  static const String noColorCouldBeJudged = 'No color could be judged';

  /// The `{score}% of {elements} read at WCAG AA` text, given its values.
  static String scoreOfElementsReadAtWcag(int score, String elements) =>
      '$score% of $elements read at WCAG AA';

  /// The `Dark theme` text.
  static const String darkTheme = 'Dark theme';

  /// The `Light theme` text.
  static const String lightTheme = 'Light theme';

  /// The `Elbow edges` text.
  static const String elbowEdges = 'Elbow edges';

  /// The `Curved edges` text.
  static const String curvedEdges = 'Curved edges';

  /// The `Every platform icon checks out` text.
  static const String everyPlatformIconChecksOut =
      'Every platform icon checks out';

  /// The `Master image` text.
  static const String masterImage = 'Master image';

  /// The `Fixes generate every icon from this image: at least {reco…` text, given its values.
  static String fixesGenerateEveryIconFromThis(
    int recommendedSize,
    int recommendedSize2,
  ) =>
      'Fixes generate every icon from this image: at least '
      '$recommendedSize×$recommendedSize2 px, square, PNG.';

  /// The `No image yet: choose one` text.
  static const String noImageYetChooseOne = 'No image yet: choose one';

  /// The `Smaller than the largest icons: they will blur` text.
  static const String smallerThanTheLargestIcons =
      'Smaller than the largest icons: they will blur';

  /// The `Not square: the center square is used` text.
  static const String notSquareTheCenterSquare =
      'Not square: the center square is used';

  /// The `No issues` text.
  static const String noIssues = 'No issues';

  /// The `Master image for the app icons` text.
  static const String masterImageForTheApp = 'Master image for the app icons';

  /// The `{colors} below WCAG AA` text, given its values.
  static String colorsBelowWcagAa(String colors) => '$colors below WCAG AA';

  /// The `{name} is not a class name` text, given its values.
  static String nameIsNotAClassName(String name) => '$name is not a class name';

  /// The `{name} is taken: pick another name` text, given its values.
  static String nameIsTakenPickAnotherName(String name) =>
      '$name is taken: pick another name';

  /// The `{state} belongs beside {widget}, in {widgetFilePath}` text, given its values.
  static String stateBelongsBesideWidget(
    String state,
    String widget,
    String widgetFilePath,
  ) => '$state belongs beside $widget, in $widgetFilePath';

  /// The `No other file uses {state}: make it private, _{state2}` text, given its values.
  static String noOtherFileUsesStateMake(String state, String state2) =>
      'No other file uses $state: make it private, _$state2';

  /// The `Tests {state}, private to {widget}: test {widget2} itself` text, given its values.
  static String testsStatePrivateToWidgetTest(
    String state,
    String widget,
    String widget2,
  ) => 'Tests $state, private to $widget: test $widget2 itself';

  /// The `Checks bypassed: -{localized}%` text, given its values.
  static String checksBypassedLocalized(String localized) =>
      'Checks bypassed: -$localized%';

  /// The `Translations live in {file}, not ARB ({parts})` text, given its values.
  static String translationsLiveInFileNotArb(String file, String parts) =>
      'Translations live in $file, not ARB ($parts)';

  /// The `'flutter gen-l10n' writes '{file}' from the ARB files, so…` text, given its values.
  static String flutterGenL10nWritesFileFrom(
    String file,
    String value,
    String take,
    String value2,
  ) =>
      '`flutter gen-l10n` writes `$file` from the ARB files, so '
      'anything only in the Dart file is lost the next time it runs: '
      '$value$take$value2.\n\nMove every translation into the ARB '
      'files once (one per language), keep hand-written helpers in '
      'their own file, and edit only the ARB files from then on.';

  /// The `test line` text.
  static const String testLine = 'test line';

  /// The `{classCount} public classes` text, given its values.
  static String classCountPublicClasses(String classCount) =>
      '$classCount public classes';

  /// The `{firstSymbol} duplicates {secondSymbol} in {secondFilePath}` text, given its values.
  static String symbolDuplicatesSymbol(
    String firstSymbol,
    String secondSymbol,
    String secondFilePath,
  ) => '$firstSymbol duplicates $secondSymbol in $secondFilePath';

  /// The `{title}: {parameters} every call gives the same value` text, given its values.
  static String titleParametersEveryCallGivesThe(
    String title,
    String parameters,
  ) => '$title: $parameters every call gives the same value';

  /// The `never passed` text.
  static const String neverPassed = 'never passed';

  /// The `always {value}` text, given its values.
  static String alwaysValue(String value) => 'always $value';

  /// The `Localize Strings` text.
  static const String localizeStrings = 'Localize Strings';

  /// The `Pass a Lookup` text.
  static const String passALookup = 'Pass a Lookup';

  /// The `Migrate to ARB` text.
  static const String migrateToArb = 'Migrate to ARB';

  /// The `Make String Constants` text.
  static const String makeStringConstants = 'Make String Constants';

  /// The `Make Number Constants` text.
  static const String makeNumberConstants = 'Make Number Constants';

  /// The `Remove Unused Keys` text.
  static const String removeUnusedKeys = 'Remove Unused Keys';

  /// The `Sort Members` text.
  static const String sortMembers = 'Sort Members';

  /// The `Sort Dependencies` text.
  static const String sortDependencies = 'Sort Dependencies';

  /// The `sorts the dependencies of each pubspec.yaml by package name` text.
  static const String sortsTheDependenciesOfEach =
      'sorts the dependencies of each pubspec.yaml by package name';

  /// The `Add Types` text.
  static const String addTypes = 'Add Types';

  /// The `adds the type annotations the always_specify_types lint a…` text.
  static const String addsTheTypeAnnotationsThe =
      'adds the type annotations the always_specify_types lint asks for';

  /// The `Remove Unused Imports` text.
  static const String removeUnusedImports = 'Remove Unused Imports';

  /// The `removes the imports dart analyze finds unused, unnecessar…` text.
  static const String removesTheImportsDartAnalyze =
      'removes the imports dart analyze finds unused, unnecessary or '
      'duplicated';

  /// The `Fix Compile Errors` text.
  static const String fixCompileErrors = 'Fix Compile Errors';

  /// What [fixCompileErrors] does, for the AI choosing it.
  static const String fixCompileErrorsPurpose =
      'fixes the compile errors having a single right fix: moved files, '
      'renames left half done, missing imports and semicolons, misspelled '
      'names';

  /// The `No compile error has a single right fix · {errors} left` text:
  /// Fix Compile Errors leaving the [errors] counted, for the AI or the
  /// user to judge.
  static String noSureFix(String errors) =>
      'No compile error has a single right fix'
      '${AppStrings.factSeparator}$errors left';

  /// The `Apply Dart Fixes` text.
  static const String applyDartFixes = 'Apply Dart Fixes';

  /// The `Fix Contrast` text.
  static const String fixContrast = 'Fix Contrast';

  /// The `draws each text and icon below WCAG AA with a color readi…` text.
  static const String drawsEachTextAndIcon =
      'draws each text and icon below WCAG AA with a color reading on '
      'its fill';

  /// The `Split Classes` text.
  static const String splitClasses = 'Split Classes';

  /// The `Fix States` text.
  static const String fixStates = 'Fix States';

  /// The `Upgrade Packages` text.
  static const String upgradePackages = 'Upgrade Packages';

  /// The `Raise SDK Constraint` text.
  static const String raiseSdkConstraint = 'Raise SDK Constraint';

  /// The `raises the SDK constraints of pubspec.yaml to what its pa…` text.
  static const String raisesTheSdkConstraintsOf =
      'raises the SDK constraints of pubspec.yaml to what its packages '
      'need';

  /// The `Add Lint Rules` text.
  static const String addLintRules = 'Add Lint Rules';

  /// The `adds the recommended lint rules to analysis_options.yaml,…` text.
  static const String addsTheRecommendedLintRules =
      'adds the recommended lint rules to analysis_options.yaml, then '
      'applies the fixes dart fix offers';

  /// The `Remove Dead Packages` text.
  static const String removeDeadPackages = 'Remove Dead Packages';

  /// The `removes the packages nothing imports from pubspec.yaml` text.
  static const String removesThePackagesNothingImports =
      'removes the packages nothing imports from pubspec.yaml';

  /// The `Remove CocoaPods` text.
  static const String removeCocoaPods = 'Remove CocoaPods';

  /// The `Translate` text.
  static const String translate = 'Translate';

  /// The `{noun}, faded by its opacity,` text, given its values.
  static String nounFadedByItsOpacity(String noun) =>
      ' $noun, faded by its opacity,';

  /// The `in the {theme} theme` text, given its values.
  static String inTheThemeTheme(String? theme) => ' in the $theme theme';

  /// The `{foreground}{what} ({hex}) on {background} ({hex2}): {rat…` text, given its values.
  static String foregroundOnBackgroundContrast(
    String foreground,
    String what,
    String hex,
    String background,
    String hex2,
    String ratio,
    String ratio2,
    String where,
  ) =>
      '$foreground$what ($hex) on $background ($hex2): $ratio:1, needs '
      '$ratio2:1$where';

  /// The `Quality {percent}` text, given its values.
  static String qualityScore(String percent) => 'Quality $percent';

  /// The `{firstLabel} (+{localized} more)` text, given its values.
  static String firstLabelLocalizedMore(String firstLabel, String localized) =>
      '$firstLabel (+$localized more)';

  /// The `Removed {files} and {declarations}` text, given its values.
  static String removedFilesAndDeclarations(
    String files,
    String declarations,
  ) => 'Removed $files and $declarations';

  /// The `kept {kept}` text, given its values.
  static String keptKept(String kept) => 'kept $kept';

  /// The `{aiVerb} with AI` text, given its values.
  static String aiVerbWithAi(String? aiVerb) => '$aiVerb with AI';

  /// The `Large text` text.
  static const String largeText = 'Large text';

  /// The `Scheme pairs` text.
  static const String schemePairs = 'Scheme pairs';

  /// The `Moved {gatheredStates} beside {gatheredStatesCount}` text, given its values.
  static String movedStatesBeside(
    String gatheredStates,
    String gatheredStatesCount,
  ) => 'Moved $gatheredStates beside $gatheredStatesCount';

  /// The `Moved {methods} out of {state}, for tests to call` text, given its values.
  static String movedMethodsOutOfStateFor(String methods, String state) =>
      'Moved $methods out of $state, for tests to call';

  /// The `Removed {testStatements} reaching into them from {keys}` text, given its values.
  static String removedTestStatementsReachingIntoThemFrom(
    String testStatements,
    String keys,
  ) => 'Removed $testStatements reaching into them from $keys';

  /// The `Made {privatizedStates} private` text, given its values.
  static String madePrivatizedStatesPrivate(String privatizedStates) =>
      'Made $privatizedStates private';

  /// The `Moved into {createdFiles}` text, given its values.
  static String movedIntoCreatedFiles(String createdFiles) =>
      'Moved into $createdFiles';

  /// The `Analyzing the project’s quality…` text.
  static const String analyzingTheProjectSQuality =
      'Analyzing the project’s quality…';

  /// The `dart analyze` text.
  static const String dartAnalyze = 'dart analyze';

  /// The `Empty` text.
  static const String empty = 'Empty';

  /// The `Flutter's default icon` text.
  static const String fluttersDefaultIcon = "Flutter's default icon";

  /// The `Launch Image` text.
  static const String launchImage = 'Launch Image';

  /// What is wrong with an iOS launch image `flutter create` wrote.
  static const String placeholderLaunchImage =
      "Launch image is still Flutter's placeholder; replace it with the "
      "app's own";

  /// The `No file assigned` text.
  static const String noFileAssigned = 'No file assigned';

  /// The `any size` text.
  static const String anySize = 'any size';

  /// The `Every State is in place` text.
  static const String everyStateIsInPlace = 'Every State is in place';

  /// The `{filePath}: {state} is in another library than {widget};…` text, given its values.
  static String filePathStateIsInAnotherLibrary(
    String filePath,
    String state,
    String widget,
  ) =>
      '$filePath: $state is in another library than $widget; move it '
      'by hand';

  /// The `Fix the States of {widgetFiles}, and the tests reaching i…` text, given its values.
  static String fixTheStatesOfWidgetFilesAnd(
    String widgetFiles,
    String capitalized,
  ) =>
      'Fix the States of $widgetFiles, and the tests reaching into '
      'them? $capitalized.';

  /// The `Fixing the States of` text.
  static const String fixingTheStatesOf = 'Fixing the States of';

  /// The `Fixed no State` text.
  static const String fixedNoState = 'Fixed no State';

  /// The `Fixing color contrast` text.
  static const String fixingColorContrast = 'Fixing color contrast';

  /// The `its value holds a dot shorthand` text.
  static const String itsValueHoldsADot = 'its value holds a dot shorthand';

  /// The `its value names {node} through an import prefix` text, given its values.
  static String itsValueNamesNodeThroughAn(String node) =>
      'its value names $node through an import prefix';

  /// The `its value names {lexeme}, which its file can't` text, given its values.
  static String itsValueNamesLexemeWhichIts(String lexeme) =>
      "its value names $lexeme, which its file can't";

  /// The `Members already sorted` text.
  static const String membersAlreadySorted = 'Members already sorted';

  /// The `Sorted members in {files}` text, given its values.
  static String sortedMembersInFiles(String files) =>
      'Sorted members in $files';

  /// The `Every file has one public class` text.
  static const String everyFileHasOnePublic = 'Every file has one public class';

  /// The `Split {files} declaring more than one public class? {capi…` text, given its values.
  static String splitFilesDeclaringMoreThanOne(
    String files,
    String capitalized,
  ) => 'Split $files declaring more than one public class? $capitalized.';

  /// The `Split {files}` text, given its values.
  static String splitFiles(String files) => 'Split $files';

  /// The `Removed {names} from {functionValue}` text, given its values.
  static String removedNamesFromFunctionValue(
    String names,
    String functionValue,
  ) => 'Removed $names from $functionValue';

  /// The `No magic number` text.
  static const String noMagicNumber = 'No magic number';

  /// The `Naming the magic numbers` text.
  static const String namingTheMagicNumbers = 'Naming the magic numbers';

  /// The `No magic number code can name` text.
  static const String noMagicNumberCodeCan = 'No magic number code can name';

  /// The `Writing the constants` text.
  static const String writingTheConstants = 'Writing the constants';

  /// The `Making number constants` text.
  static const String makingNumberConstants = 'Making number constants';

  /// The `Named {numbers} as {constants} in {files}` text, given its values.
  static String namedNumbersAsConstantsInFiles(
    String numbers,
    String constants,
    String files,
  ) => 'Named $numbers as $constants in $files';

  /// The `Added {package}` text, given its values.
  static String addedPackage(String package) => 'Added $package';

  /// The `dart fix fixed {files}` text, given its values.
  static String dartFixFixedFiles(String files) => 'dart fix fixed $files';

  /// The `{issues} left` text: what `dart analyze` still reports once a fix
  /// ran, given its count.
  static String issuesLeft(String issues) => '$issues left';

  /// The `No dead code` text.
  static const String noDeadCode = 'No dead code';

  /// The `No dead code can go: {kept}` text, given its values.
  static String noDeadCodeCanGoKept(String kept) =>
      'No dead code can go: $kept';

  /// The `Deletes {deleted}.` text, given its values.
  static String deletesDeleted(String deleted) => 'Deletes $deleted.';

  /// The `Removes {removed}.` text, given its values.
  static String removesRemoved(String removed) => 'Removes $removed.';

  /// The `Keeps {kept}.` text, given its values.
  static String keepsKept(String kept) => 'Keeps $kept.';

  /// The `Finding the dead parameters` text.
  static const String findingTheDeadParameters = 'Finding the dead parameters';

  /// The `No dead parameter code can remove` text.
  static const String noDeadParameterCodeCan =
      'No dead parameter code can remove';

  /// The `Removing the dead parameters` text.
  static const String removingTheDeadParameters =
      'Removing the dead parameters';

  /// The `Removing dead parameters` text.
  static const String removingDeadParameters = 'Removing dead parameters';

  /// The `Run it again for {functions} more` text, given its values.
  static String runItAgainForFunctionsMore(String functions) =>
      'Run it again for $functions more';

  /// The `the surface` text.
  static const String theSurface = 'the surface';

  /// The `the {widget} background` text, given its values.
  static String theWidgetBackground(String widget) => 'the $widget background';

  /// The `The SDK constraints already match the packages` text.
  static const String theSdkConstraintsAlreadyMatch =
      'The SDK constraints already match the packages';

  /// The `Raised {raised}` text, given its values.
  static String raisedRaised(String raised) => 'Raised $raised';

  /// The `No color code can fix` text.
  static const String noColorCodeCanFix = 'No color code can fix';

  /// The `Fixed {colors} in {files}` text, given its values.
  static String fixedColorsInFiles(String colors, String files) =>
      'Fixed $colors in $files';

  /// The `Can't be read here: Material 3's default is assumed` text.
  static const String cantBeReadHereMaterial =
      "Can't be read here: Material 3's default is assumed";

  /// The `Material 3's default` text.
  static const String material3sDefault = "Material 3's default";

  /// The `{verb} {path} ({value} of {allCount})…` text, given its values.
  static String verbPathValueOfAllCount(
    String verb,
    String path,
    String value,
    String allCount,
  ) => '$verb $path ($value of $allCount)…';

  /// The `Cancelled` text.
  static const String cancelled = 'Cancelled';

  /// The `left {skipped}` text, given its values.
  static String leftSkipped(String skipped) => 'left $skipped';

  /// The `No unused keys` text.
  static const String noUnusedKeys = 'No unused keys';

  /// The `{keys} {keysCount} not used by the code: each is removed…` text, given its values.
  static String keysKeysCountNotUsedByThe(String keys, String keysCount) =>
      '$keys $keysCount not used by the code: each is removed from '
      'every ARB file with its metadata, and the classes are '
      'regenerated.';

  /// The `{fixLabel}: fixed {files}` text, given its values.
  static String fixLabelFixedFiles(String fixLabel, String files) =>
      '$fixLabel: fixed $files';

  /// The `Written out with ColorScheme(…)` text.
  static const String writtenOutWithColorScheme =
      'Written out with ColorScheme(…)';

  /// The `The Material 2 defaults of {fullName}()` text, given its values.
  static String material2DefaultsOf(String fullName) =>
      'The Material 2 defaults of $fullName()';

  /// The `Generated from the seed {shown}{value}` text, given its values.
  static String generatedFromSeed(String shown, String value) =>
      'Generated from the seed $shown$value';

  /// The `Removing dead code` text.
  static const String removingDeadCode = 'Removing dead code';

  /// The `{where}: {user} names it` text, given its values.
  static String whereUserNamesIt(String where, String user) =>
      '$where: $user names it';

  /// The `{path}: {keeping} imports it` text, given its values.
  static String pathKeepingImportsIt(String path, String keeping) =>
      '$path: $keeping imports it';

  /// The `{where}: not found` text, given its values.
  static String whereNotFound(String where) => '$where: not found';

  /// The `{where}: a parameter, which its callers pass` text, given its values.
  static String keptAsParameter(String where) =>
      '$where: a parameter, which its callers pass';

  /// The `{where}: an override` text, given its values.
  static String whereAnOverride(String where) => '$where: an override';

  /// The `{where}: declared with other variables` text, given its values.
  static String keptWithOtherVariables(String where) =>
      '$where: declared with other variables';

  /// What the analyzer's dead code finding names when no declaration is
  /// found: the statements nothing reaches.
  static const String unreachableCode = 'unreachable code';

  /// The `{where}: not whole statements of a block` text, given its
  /// values: unreachable code or a label code can't cut alone.
  static String keptNotWholeStatements(String where) =>
      '$where: not whole statements of a block';

  /// The `{where}: an enum value` text, given its values.
  static String keptEnumValue(String where) => '$where: an enum value';

  /// The `{where}: its class's only constructor` text, given its values,
  /// as removing it would let others build the class.
  static String keptOnlyConstructor(String where) =>
      "$where: its class's only constructor";

  /// The `{where}: its value may do something` text, given its values.
  static String keptValueMayDoSomething(String where) =>
      '$where: its value may do something';

  /// The `{where}: set in {file}` text, given its values: a private name
  /// set in another file of its library.
  static String keptSetIn(String where, String file) => '$where: set in $file';

  /// The `{where}: set inside an expression` text, given its values.
  static String keptStillSet(String where) =>
      '$where: set inside an expression';

  /// The `its widget` text.
  static const String itsWidget = 'its widget';

  /// The `their widgets` text.
  static const String theirWidgets = 'their widgets';

  /// The `widget file` text.
  static const String widgetFile = 'widget file';

  /// The `{gapName} to {raised}` text, given its values.
  static String gapNameToRaised(String gapName, String raised) =>
      '$gapName to $raised';

  /// The `its value is a dot shorthand` text.
  static const String itsValueIsADot = 'its value is a dot shorthand';

  /// The `its type is not in scope` text.
  static const String itsTypeIsNotIn = 'its type is not in scope';

  /// The `Review strings` text.
  static const String reviewStrings = 'Review strings';

  /// The `The AI is busy: wait for it or stop it` text.
  static const String theAiIsBusyWait =
      'The AI is busy: wait for it or stop it';

  /// The `AAA 7:1+` text.
  static const String contrastAaa = 'AAA 7:1+';

  /// The `AA 4.5:1+` text.
  static const String contrastAa = 'AA 4.5:1+';

  /// The `Large 3:1+` text.
  static const String contrastLarge = 'Large 3:1+';

  /// The `Under 3:1` text.
  static const String contrastUnder = 'Under 3:1';

  /// The `Color scheme` text.
  static const String colorScheme = 'Color scheme';

  /// The `Regenerate App Icons` text.
  static const String regenerateAppIcons = 'Regenerate App Icons';

  /// The `Reading the master image…` text.
  static const String readingTheMasterImage = 'Reading the master image…';

  /// The `Color contrast` text.
  static const String colorContrast = 'Color contrast';

  /// The `Text needs a contrast of 4.5:1 with what it is drawn on,…` text.
  static const String textNeedsAContrastOf =
      "Text needs a contrast of 4.5:1 with what it is drawn on, large "
      "text and icons 3:1 (WCAG 2 level AA), in every theme the app "
      "renders:\n\n- Draw on a fill with that fill's on-color: "
      "`onPrimary` on `primary`, `onSurface` on `surface`, rather than "
      "a fixed color.\n- Dim text with `onSurfaceVariant`, not with an "
      "opacity: faded text lets its background through.\n- Take colors "
      "from `Theme.of(context).colorScheme`, which follow the dark "
      "theme, rather than `Colors.black` or `Colors.grey`.\n- In a "
      "`ColorScheme` you write, pick each on-color so it reads on its "
      "fill.\n\nEnd a line the check misjudges with `// ignore: "
      "fcheck_color_contrast`.";

  /// The `{path} changed since the review: check again` text, given its values.
  static String pathChangedSinceTheReviewCheck(String path) =>
      '$path changed since the review: check again';

  /// The `Widget States` text.
  static const String widgetStates = 'Widget States';

  /// The `Tests reaching into States` text.
  static const String testsReachingIntoStates = 'Tests reaching into States';

  /// The `A stateful widget is two classes: the widget, and the 'St…` text.
  static const String aStatefulWidgetIsTwo =
      'A stateful widget is two classes: the widget, and the `State` '
      'its `createState()` makes. The `State` is part of its widget, '
      'not a class of its own';

  /// The `public only when other files of the app reach it by name,…` text.
  static const String publicOnlyWhenOtherFiles =
      "public only when other files of the app reach it by name, "
      "through a `GlobalKey<FooState>`, as Flutter's `FormState` is";

  /// The `A widget's 'State' is private to its widget: nothing outs…` text.
  static const String aWidgetsStateIsPrivate =
      "A widget's `State` is private to its widget: nothing outside "
      "it, a test least of all, is meant to reach into it. A test "
      "doing so, `tester.state<FooState>(…)`, is wrong: it checks how "
      "the widget works instead of what it does, breaks whenever the "
      "`State` changes though the widget still works, passes though "
      "the widget is broken, and keeps the `State` public only for "
      "itself.\n\nA widget test checks what the widget does, as its "
      "users see it:\n\n- what it shows: `find.text`, `find.byType`, "
      "`find.byKey`, and the widgets it builds, such as "
      "`tester.widget<CustomPaint>(…).painter`;\n- what it calls: the "
      "callbacks passed to it, recorded by the test (`onChanged: "
      "(value) => changed = value`);\n- acting as a user does: "
      "`tester.tap`, `tester.drag`, `tester.enterText`, then "
      "`tester.pump()`.\n\nA fact the widget never shows, such as a "
      "private field, is no fact of the widget: its check goes. **Fix "
      "States** removes every statement reaching into a `State`, with "
      "what only they used, a test left empty and the imports no "
      "longer used, then makes the `State` private; write the checks "
      "the widget calls for as you see fit.";

  /// The `Dart analyzer` text.
  static const String dartAnalyzer = 'Dart analyzer';

  /// The `'dart analyze' reports what the Dart compiler and the lin…` text.
  static const String dartAnalyzeReportsWhatThe =
      '`dart analyze` reports what the Dart compiler and the lints of '
      '`analysis_options.yaml` find. Fix the errors first: the app '
      'does not build with them. Many diagnostics have an automatic '
      'fix, which `dart fix --apply` makes: apply it first, then fix '
      'the rest.';

  /// The `Text shown to users belongs in the ARB files so it can be…` text.
  static const String textShownToUsersBelongs =
      'Text shown to users belongs in the ARB files so it can be '
      'translated:\n\n1. Add the string to the template ARB file '
      '(`lib/l10n/app_en.arb`) under a descriptive camelCase key, with '
      'a `@key` description.\n2. Add the same key to every other ARB '
      'file.\n3. Read it with `AppLocalizations.of(context)!.yourKey`; '
      'a string with values uses an ARB placeholder such as '
      '`{count}`.\n4. Text users never see (data ids such as Firestore '
      'collection and field names, date formats, map keys, log '
      'messages) becomes a named constant instead.';

  /// The `The project is not localized yet: set up 'flutter_localiz…` text.
  static const String theProjectIsNotLocalized =
      'The project is not localized yet: set up '
      '`flutter_localizations`, `generate: true` and '
      '`lib/l10n/app_en.arb` first (the Localization tab does it for '
      'you).\n\n';

  /// The `Every key of the template ARB file needs a real translati…` text.
  static const String everyKeyOfTheTemplate =
      'Every key of the template ARB file needs a real translation in '
      'each language: add missing or empty keys, translate text still '
      'in the base language, keep every `{placeholder}` of the '
      'template, and remove duplicate or unused keys.';

  /// The `Dead parameters` text.
  static const String deadParameters = 'Dead parameters';

  /// The `A parameter every call gives the same value offers a choi…` text.
  static const String aParameterEveryCallGives =
      "A parameter every call gives the same value offers a choice no "
      "one makes: each reader still wonders what else it could be, and "
      "each caller still passes or skips it. Remove it, and write its "
      "value where the function reads it.\n\nOnly the project's own "
      "calls count: an app has no other, and a package's public API, "
      "which other packages call, is never judged. A test passing "
      "another value keeps the parameter, as it is a seam the test "
      "uses.\n\nEnd the parameter's line, or its function's, with `// "
      "ignore: fcheck_dead_parameter` to keep it.";

  /// Why a dead parameter is kept: its import would add the Layers issue
  /// [message].
  static String itsImportWouldAddALayers(String message) =>
      AppStrings.wouldAddLayersIssue('its import', message);

  /// The `a generated file calls it` text.
  static const String aGeneratedFileCallsIt = 'a generated file calls it';

  /// The `its fields' values need several imports` text.
  static const String itsFieldsValuesNeedSeveral =
      "its fields' values need several imports";

  /// The `its changes meet: fix the others first` text.
  static const String itsChangesMeetFixThe =
      'its changes meet: fix the others first';

  /// The `not analyzed` text.
  static const String notAnalyzed = 'not analyzed';

  /// The `changed since the analysis` text.
  static const String changedSinceTheAnalysis = 'changed since the analysis';

  /// The `of an unknown type` text.
  static const String ofAnUnknownType = 'of an unknown type';

  /// The `Make number constants` text.
  static const String makeNumberConstantsStep = 'Make number constants';

  /// The `dart analyze failed: {errors}` text, given its values.
  static String dartAnalyzeFailedErrors(String errors) =>
      'dart analyze failed: $errors';

  /// The `Analyzing the project…` text.
  static const String analyzingTheProject = 'Analyzing the project…';

  /// The `{fixLabel} has no handler` text, given its values.
  static String fixLabelHasNoHandler(String fixLabel) =>
      '$fixLabel has no handler';

  /// The `its values need several imports` text.
  static const String itsValuesNeedSeveralImports =
      'its values need several imports';

  /// The `its function assigns '{useName}'` text, given its values.
  static String itsFunctionAssignsUseName(String useName) =>
      'its function assigns `$useName`';

  /// The `code can't settle '{parent}'` text, given its values.
  static String codeCantSettleParent(String parent) =>
      "code can't settle `$parent`";

  /// The `code can't settle '{parent}' with null` text, given its values.
  static String codeCantSettleParentWithNull(String parent) =>
      "code can't settle `$parent` with null";

  /// The `a collection 'if' code can't remove` text.
  static const String aCollectionIfCodeCant =
      "a collection `if` code can't remove";

  /// The `apply dart fix` action, as a failure names it.
  static const String applyDartFix = 'apply dart fix';

  /// The `dart fix --dry-run failed` text.
  static const String dartFixDryRunFailed = 'dart fix --dry-run failed';

  /// The `Add {directive}` text: what Fix Compile Errors did for a library
  /// not imported.
  static String addedDirective(String directive) => 'Add $directive';

  /// The `Change '{from}' to '{to}'` text: what Fix Compile Errors did to a
  /// name or a file renamed, as the Dart analyzer words its own fixes.
  static String changedName(String from, String to) =>
      "Change '$from' to '$to'";

  /// The `Reading the compile errors…` text: Fix Compile Errors' first
  /// step.
  static const String readingCompileErrors = 'Reading the compile errors…';

  /// The `The compile errors could not be read` text: the analysis behind
  /// Fix Compile Errors stopped or took too long.
  static const String compileErrorsUnread =
      'The compile errors could not be read';

  /// The `Fixing {errors}…` text: Fix Compile Errors' step making the fixes
  /// it is sure of.
  static String fixingErrors(String errors) => 'Fixing $errors…';

  /// Flutter's convention for a stateful widget's two classes, as
  /// Markdown, for the user and the AI.
  static const String widgetStatesGuidance =
      '$aStatefulWidgetIsTwo:\n\n'
      '- it lives beside its widget, in the widget\'s file, not in a part '
      'file or a file of its own;\n'
      '- it is private (`_FooState`), as only its widget makes it; it stays '
      '$publicOnlyWhenOtherFiles; never for a '
      'test, which checks the widget itself (see $testsReachingIntoStates).\n\n'
      '**Fix States** moves each `State` beside its widget and makes it '
      'private when no other file names it. Start a file with '
      '`// ignore: fcheck_widget_state`, or end a `State`\'s line with it, '
      'to leave it as it is.';

  /// Why a file declares one public class, and how a stateful widget's
  /// two classes count as one.
  static const String oneClassPerFileGuidance =
      'A file declares one public class, named as the file, so each class '
      'is found by its file name and imported alone.\n\n'
      '$aStatefulWidgetIsTwo: it lives in the widget\'s file, '
      'private (`_FooState`), and the pair counts as one class. A `State` '
      'stays $publicOnlyWhenOtherFiles; a test reaching into it '
      'can check the widget itself instead.\n\n'
      'To keep a file as it is, start it with '
      '`// ignore: fcheck_one_class_per_file`, before any code: fCheck and '
      'Split Classes leave it alone, and the score counts it as a bypassed '
      'check.';
}
