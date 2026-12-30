// ignore: fcheck_hardcoded_strings

part of 'app_strings.dart';

/// Text of the Run & Debug tab: platforms, builds, runs, the debugger, the
/// widget inspector and the output.
class RunStrings {
  RunStrings._();

  /// The help [RunStrings.run] shows in the Run & Debug tab.
  static const List<String> runDetails = [
    'Runs the Flutter application in release mode',
    'Builds and launches the app',
    'Uses optimized production binaries',
    'Hot reload disabled for performance',
    'Designed for production deployment',
  ];

  /// The help [RunStrings.profile] shows.
  static const List<String> profileDetails = [
    'Runs the Flutter application in profile mode, as fast as in release mode',
    'The Performance pane records how long each frame takes',
    'Needs a real device on iOS and Android: simulators and emulators have no profile mode',
    'No hot reload, debugger nor widget inspector',
  ];

  /// The help [RunStrings.debug] shows.
  static const List<String> debugDetails = [
    'Runs the Flutter application in debug mode',
    "Each save hot reloads the running app, keeping its state; a change hot reload can't apply restarts it",
    'Hot Reload and Hot Restart, in the title bar or the Run menu, apply the saved code at once',
    'Includes debugging tools and assertions',
  ];

  /// The help [clean] shows in the Run & Debug tab.
  static const List<String> cleanDetails = [
    'Runs flutter clean',
    'Deletes the build/ and .dart_tool/ folders',
    'Removes generated platform files, such as plugin registrants',
    'The next build starts from scratch',
  ];

  /// The last build of a platform never built.
  static const String never = 'Never';

  /// The `Fix Errors` text: the console's AI button on errors other than
  /// a failed build's.
  static const String fixErrors = 'Fix Errors';

  /// Where the errors Fix Errors sends come from, in the Run tab.
  static const String aiErrorsOfApp = 'running the app';

  /// The `Not built` text.
  static const String notBuilt = 'Not built';

  /// The platform named [name], marked as not configured unless the
  /// project [configured] it.
  static String platformLabel(String name, {required bool configured}) =>
      configured ? name : '$name (not configured)';

  /// The `Run` text.
  static const String run = 'Run';

  /// Running the app in profile mode.
  static const String profile = 'Profile';

  /// What [profile] does.
  static const String profileDescription =
      'Run application in profile mode to measure its frames';

  /// The pane measuring the frames of the app run.
  static const String performance = 'Performance';

  /// Recording the frames the app draws.
  static const String recordFrames = 'Record Frames';

  /// Forgetting the frames recorded.
  static const String clearFrames = 'Clear Frames';

  /// What the Performance pane shows before any recording.
  static const String performanceNotRecorded =
      'Turn on Record Frames, then use the app';

  /// What the Performance pane shows until the app draws a frame.
  static const String performanceWaiting =
      'Recording: use the app to draw frames';

  /// What the Performance pane says of an app debugged.
  static const String performanceDebugNote =
      'Rebuilds are exact, times longer than the app takes: Profile measures them';

  /// What the Performance pane says of an app profiled.
  static const String performanceProfileNote =
      'Times as the app takes: Debug tells which widgets rebuild';

  /// What the Performance pane shows when no widget was rebuilt.
  static const String performanceNoRebuild = 'No widget of the project rebuilt';

  /// One frame, as counted.
  static const String frameNoun = 'frame';

  /// One rebuild, as counted.
  static const String rebuildNoun = 'rebuild';

  /// Names the frame [number].
  static String frameNumbered(int number) => 'Frame $number';

  /// Tells the [time] building a frame took.
  static String frameBuild(String time) => 'build $time';

  /// Tells the [time] rastering a frame took.
  static String frameRaster(String time) => 'raster $time';

  /// Tells how many of the frames are slow.
  static String slowFrames(int slow) => '$slow slow';

  /// Tells the [time] the longest frame took.
  static String longestFrame(String time) => 'longest $time';

  /// A [time] in milliseconds.
  static String milliseconds(String time) => '$time ms';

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

  /// The tooltip of the Stop a running task named [title] turns into.
  static String stopTask(String title) => '${AppStrings.stop} $title';

  /// What the share of comment lines counts, after it: `12% comment lines`.
  static const String commentLines = 'comment lines';

  /// What the share of code tests reach counts, after it.
  static const String reachableFromTests = 'reachable from tests';

  /// What a count of [tests] counts, in [files], counted: `tests in 3
  /// files`, after the figure `12`.
  static String testsIn(int tests, String files) =>
      '${tests == 1 ? AppStrings.testNoun : '${AppStrings.testNoun}s'} in $files';

  /// The Run & Debug tab's action running the app in debug mode.
  static const String debug = 'Debug';

  /// What [run] does in the Run & Debug tab.
  static const String runDescription = 'Run application in release mode';

  /// What [debug] does.
  static const String debugDescription =
      'Run application in debug mode with hot reload';

  /// The first line of a build's output, for target [label].
  static String buildingFor(String label) => 'Building for $label…';

  /// A build's outcome once it succeeded, for target [label].
  static String buildSucceededFor(String label) =>
      'Build completed successfully for $label';

  /// A build's outcome once it failed with [exitCode].
  static String buildFailedWith(int exitCode) =>
      AppStrings.failedWithExitCode(build, exitCode);

  /// The prefix of a build's error.
  static const String buildError = 'Build error: ';

  /// The first line of Clean's output.
  static const String cleaningProject = 'Cleaning Flutter project…';

  /// Clean's outcome once it succeeded.
  static const String projectCleaned = 'Project cleaned successfully';

  /// Clean's outcome once it failed with [exitCode].
  static String cleanFailedWith(int exitCode) =>
      AppStrings.failedWithExitCode(AppStrings.clean, exitCode);

  /// The prefix of Clean's error.
  static const String cleanError = 'Clean error: ';

  /// The first line of the output of an app debugged.
  static const String startingDebug = 'Debugging Flutter app…';

  /// The first line of the output of an app profiled.
  static const String startingProfile = 'Profiling Flutter app…';

  /// The first line of the output of an app run in release mode.
  static const String startingRelease = 'Running Flutter app…';

  /// The outcome of [debug] once the app ended well.
  static const String debugSucceeded = 'App debugged successfully';

  /// The outcome of [profile] once the app ended well.
  static const String profileSucceeded = 'App profiled successfully';

  /// The outcome of [run] once the app ended well.
  static const String releaseSucceeded = 'App ran successfully';

  /// What failed when [debug] did.
  static const String debugFailed = 'App debug';

  /// What failed when [profile] did.
  static const String profileFailed = 'App profile';

  /// What failed when [run] did.
  static const String releaseFailed = 'App run';

  /// The prefix of a run's error.
  static const String runError = 'Run error: ';

  /// The `Open in Xcode` text: the console's fix when Xcode has no Apple
  /// account to sign with.
  static const String openInXcode = 'Open in Xcode';

  /// The `Update Signing` text: the console's fix of a provisioning
  /// profile Xcode must renew.
  static const String updateSigning = 'Update Signing';

  /// The `Update Pods` text: the console's fix of CocoaPods specs too old
  /// for a plugin.
  static const String updatePods = 'Update Pods';

  /// Why a build failed when Xcode has no Apple account.
  static const String xcodeAccountMissingReason =
      'Xcode has no Apple account signed in, so it can\'t make or renew '
      'the provisioning profile the app signs with.';

  /// Why a build failed when its provisioning profile is out of date.
  static const String signingProfileOutdatedReason =
      'The provisioning profile doesn\'t hold the certificate or the '
      'capabilities the app signs with, as after a certificate was '
      'renewed, and Flutter\'s macOS build never lets Xcode renew it.';

  /// Why a build failed when the CocoaPods specs are too old.
  static const String podSpecsOutdatedReason =
      'The CocoaPods specs on this computer are too old for the versions '
      'a plugin needs.';

  /// The first line of a build fix's output, running [fix].
  static String fixingBuild(String fix) => '$fix…';

  /// The outcome of [openInXcode]: what to do there.
  static const String openedInXcode =
      'Opened in Xcode: add your Apple account in Xcode › Settings › '
      'Accounts, then run the app again';

  /// A build fix's outcome once it succeeded, but [openInXcode]'s
  /// ([openedInXcode]): run the app again.
  static String buildFixSucceeded(String fix) =>
      '$fix succeeded: run the app again';

  /// A build fix's outcome once it failed with [exitCode].
  static String buildFixFailedWith(String fix, int exitCode) =>
      AppStrings.failedWithExitCode(fix, exitCode);

  /// The prefix of a build fix's error.
  static const String buildFixError = 'Fix error: ';

  /// The File menu's item creating a Git repository in the project.
  static const String initializeRepository = 'Initialize Repository';

  /// The FIDE menu's item showing the About dialog.
  static const String about = 'About';

  /// The Edit menu.
  static const String edit = 'Edit';

  /// The View menu.
  static const String view = 'View';

  /// The Edit menu's item clearing the terminal.
  static const String clearTerminal = 'Clear Terminal';

  /// The View menu's item showing the left panel's next tab.
  static const String nextLeftPanelTab = 'Next Left Panel Tab';

  /// The View menu's item showing the right panel's next tab.
  static const String nextRightPanelTab = 'Next Right Panel Tab';

  /// The File menu's Go to File.
  static const String goToFileCommand = 'Go to File…';

  /// The File menu's Run Command.
  static const String runCommand = 'Run Command…';

  /// The File menu's Open File.
  static const String openFileCommand = '${EditorStrings.openFile}…';

  /// The File menu's Open Existing Project, wherever offered.
  static const String openProjectCommand = 'Open Existing Project…';

  /// The File menu's Create New Project.
  static const String createProjectCommand = 'Create New Project…';

  /// The File menu's Close Project.
  static const String closeProject = 'Close Project';

  /// The `Flutter {arguments} failed with exit code {exitCode}` text, given its values.
  static String flutterArgumentsFailedWithExitCode(
    String arguments,
    int exitCode,
  ) => AppStrings.failedWithExitCode(
    '${PackageStrings.flutter} $arguments',
    exitCode,
  );

  /// The `Last build` text.
  static const String lastBuild = 'Last build';

  /// The `All Output` text.
  static const String allOutput = 'All Output';

  /// The `Errors` text.
  static const String errors = 'Errors';

  /// The `Warnings` text.
  static const String warnings = 'Warnings';

  /// The `Continue` text.
  static const String continueText = 'Continue';

  /// The `Pause` text.
  static const String pause = 'Pause';

  /// The `Step Over` text.
  static const String stepOver = 'Step Over';

  /// The `Step Into` text.
  static const String stepInto = 'Step Into';

  /// The `Step Out` text.
  static const String stepOut = 'Step Out';

  /// The `… {dropped} earlier lines dropped` text, given its values.
  static String droppedEarlierLinesDropped(int dropped) =>
      '… $dropped earlier lines dropped';

  /// The `Android` text.
  static const String android = 'Android';

  /// The `iOS` text.
  static const String ios = 'iOS';

  /// The `macOS` text.
  static const String macos = 'macOS';

  /// What a failed terminal start names: `Failed to start the terminal`.
  static const String startTheTerminal = 'start the terminal';

  /// The `Web` text.
  static const String web = 'Web';

  /// The browser web apps run in, `flutter run -d chrome`'s device.
  static const String chrome = 'Chrome';

  /// The `Linux` text.
  static const String linux = 'Linux';

  /// The `Windows` text.
  static const String windows = 'Windows';

  /// The button adding the platform picked to the project.
  static const String addPlatform = 'Add Platform';

  /// What [addPlatform] does, on its tooltip.
  static const String addPlatformTooltip =
      'Creates its native project, as flutter create does, your code left '
      'as it is';

  /// The button removing the platform picked from the project.
  static const String removePlatform = 'Remove Platform';

  /// What [removePlatform] deletes, on its tooltip: the [folder].
  static String removePlatformTooltip(String folder) =>
      'Deletes the $folder folder';

  /// Why [removePlatform] is disabled.
  static const String platformIsBusy = 'Stop its builds and runs first';

  /// The step of a platform added while Flutter creates it.
  static String creatingPlatform(String platform) =>
      'Creating the $platform app…';

  /// The step of a platform added while `pub get` registers its plugins.
  static const String gettingPackages = 'Getting the packages…';

  /// The step of a platform removed.
  static String removingPlatform(String platform) =>
      'Removing the $platform app…';

  /// The outcome of a platform added, its app's [identifier] when it has
  /// one, which the user checks before publishing.
  static String platformAdded(String platform, String? identifier) =>
      identifier == null
      ? '$platform added'
      : '$platform added, its app identified as $identifier';

  /// The outcome of a platform removed.
  static String platformRemoved(String platform) => '$platform removed';

  /// Asks whether to remove [platform], whose [folder] goes.
  static String removePlatformQuestion(String platform, String folder) =>
      'Remove $platform from this project? This deletes the $folder folder: '
      'its native project, settings and app icons.';

  /// What follows [removePlatformQuestion] when Git has every file.
  static const String gitBringsItBack =
      'Discarding the change in the Git tab brings it back.';

  /// What follows [removePlatformQuestion] outside a Git repository.
  static const String nothingBringsItBack =
      'This project is not in Git, so nothing brings it back.';

  /// What follows [removePlatformQuestion] when Git lacks some files,
  /// [files] listing them.
  static String gitLacksFiles(String files) =>
      'Git has no copy of these, so they are gone for good:\n$files';

  /// Why a platform isn't added: its folder is there.
  static String platformAlreadyThere(String platform) =>
      'The project already has its $platform folder';

  /// Why a platform isn't added: the Flutter tool has [platform] turned
  /// off, [command] turning it on.
  static String platformIsOffInFlutter(String platform, String command) =>
      'Flutter has $platform turned off. Run $command, then add it again';

  /// Why a project's platforms can't change: it is no app.
  static const String platformsAreForApps =
      'Only an app has platforms to add or remove, and this project is a '
      'plugin, a package or a module';

  /// The `this operating system` text.
  static const String thisOperatingSystem = 'this operating system';

  /// The `You cannot build {displayName} apps from {hostName}.` text, given its values.
  static String youCannotBuildDisplayNameAppsFrom(
    String displayName,
    String hostName,
  ) => 'You cannot build $displayName apps from $hostName.';

  /// The `Build APK` text.
  static const String buildApk = 'Build APK';

  /// The `Build an installable Android package (APK)` text.
  static const String buildAnInstallableAndroidPackage =
      'Build an installable Android package (APK)';

  /// The `Builds an Android app package (APK) for the selected plat…` text.
  static const String buildsAnAndroidAppPackage =
      'Builds an Android app package (APK) for the selected platform';

  /// The `Compiles Dart code to native ARM/x86 binaries` text.
  static const String compilesDartCodeToNative =
      'Compiles Dart code to native ARM/x86 binaries';

  /// The `Bundles Flutter engine and assets` text.
  static const String bundlesFlutterEngineAndAssets =
      'Bundles Flutter engine and assets';

  /// The `Creates installable .apk file` text.
  static const String createsInstallableApkFile =
      'Creates installable .apk file';

  /// The `Targets debug or release configurations` text.
  static const String targetsDebugOrReleaseConfigurations =
      'Targets debug or release configurations';

  /// The `Build AAB` text.
  static const String buildAab = 'Build AAB';

  /// The `Build Android App Bundle for Play Store` text.
  static const String buildAndroidAppBundleFor =
      'Build Android App Bundle for Play Store';

  /// The `Builds an Android App Bundle (AAB) for Google Play Store` text.
  static const String buildsAnAndroidAppBundle =
      'Builds an Android App Bundle (AAB) for Google Play Store';

  /// The `Contains optimized app binaries for multiple ABIs` text.
  static const String containsOptimizedAppBinariesFor =
      'Contains optimized app binaries for multiple ABIs';

  /// The `Includes assets and Flutter engine` text.
  static const String includesAssetsAndFlutterEngine =
      'Includes assets and Flutter engine';

  /// The `Smaller downloads through dynamic feature delivery` text.
  static const String smallerDownloadsThroughDynamicFeature =
      'Smaller downloads through dynamic feature delivery';

  /// The `Required format for Play Store submissions` text.
  static const String requiredFormatForPlayStore =
      'Required format for Play Store submissions';

  /// The `Build` text.
  static const String build = 'Build';

  /// The `Build application for {displayName} platform` text, given its values.
  static String buildApplicationForDisplayNamePlatform(String displayName) =>
      'Build application for $displayName platform';

  /// The `Builds the Flutter application for the selected platform` text.
  static const String buildsTheFlutterApplicationFor =
      'Builds the Flutter application for the selected platform';

  /// The `Compiles Dart code to native platform binaries` text.
  static const String compilesDartCodeToPlatformBinaries =
      'Compiles Dart code to native platform binaries';

  /// The `Bundles Flutter engine and platform-specific files` text.
  static const String bundlesFlutterEngineAndPlatform =
      'Bundles Flutter engine and platform-specific files';

  /// The `Creates platform-specific application bundle` text.
  static const String createsPlatformSpecificApplicationBundle =
      'Creates platform-specific application bundle';

  /// The `Optimizes for target platform requirements` text.
  static const String optimizesForTargetPlatformRequirements =
      'Optimizes for target platform requirements';

  /// The `Output` text.
  static const String output = 'Output';

  /// The `Hot Reload` text.
  static const String hotReload = 'Hot Reload';

  /// The `Hot Restart` text.
  static const String hotRestart = 'Hot Restart';

  /// The `Remove All` text.
  static const String removeAll = 'Remove All';

  /// The `Exited with {exitCode}` text, given its values.
  static String exitedWithExitCode(int exitCode) => 'Exited with $exitCode';

  /// The `Indexed ({numColors} colors)` text, given its values.
  static String indexedNumColorsColors(int numColors) =>
      'Indexed ($numColors colors)';

  /// The `No` text.
  static const String no = 'No';

  /// The `{value} DPI` text, given its values.
  static String valueDpi(int value) => '$value DPI';

  /// The `Forever` text.
  static const String forever = 'Forever';

  /// The `{size} px` text, given its values.
  static String sizePx(int size) => '$size px';

  /// The `Scales to any size` text.
  static const String scalesToAnySize = 'Scales to any size';

  /// The `{lines} never run` text, given its values.
  static String linesNeverRun(String lines) => '$lines never run';

  /// The `{lines} all run` text, given its values.
  static String linesAllRun(String lines) => '$lines all run';

  /// The `{words} not in the word lists` text, given its values.
  static String wordsNotInTheWordLists(String words) =>
      '$words not in the word lists';

  /// The `{words} known` text, given its values.
  static String wordsKnown(String words) => '$words known';

  /// The `{localized} more in tests` text, given its values.
  static String localizedMoreInTests(String localized) =>
      '$localized more in tests';

  /// The `{judged} at WCAG AA` text, given its values.
  static String judgedAtWcagAa(String judged) => '$judged at WCAG AA';

  /// The `{localized} of {judged} below WCAG AA` text, given its values.
  static String localizedOfJudgedBelowWcagAa(String localized, String judged) =>
      '$localized of $judged below WCAG AA';

  /// The menu entry quitting the app named [appName].
  static String quitApp(String appName) => 'Quit $appName';

  /// The About dialog's legal line for the app named [appName].
  static String copyrightOf(String appName) => '© 2025 $appName';

  /// The `This project is the running app; cleaning it would delete…` text.
  static const String thisProjectIsTheRunning =
      "This project is the running app; cleaning it would delete the "
      "app's own files. Quit the app and clean from a terminal instead.";

  /// The `Clear Output` text.
  static const String clearOutput = 'Clear Output';

  /// The `Show in Context` text.
  static const String showInContext = 'Show in Context';

  /// The `Call Stack` text.
  static const String callStack = 'Call Stack';

  /// The `Variables` text.
  static const String variables = 'Variables';

  /// The `Watch` text.
  static const String watch = 'Watch';

  /// The `Breakpoints` text.
  static const String breakpoints = 'Breakpoints';

  /// The `Widget Details` text.
  static const String widgetDetails = 'Widget Details';

  /// The `Remove Expression` text.
  static const String removeExpression = 'Remove Expression';

  /// The `Remove Breakpoint` text.
  static const String removeBreakpoint = 'Remove Breakpoint';

  /// The `flutter {arguments} exited with {exitCode}` text, given its values.
  static String flutterArgumentsExitedWithExitCode(
    String arguments,
    int exitCode,
  ) => 'flutter $arguments exited with $exitCode';

  /// The `The app is not running` text.
  static const String theAppIsNotRunning = 'The app is not running';

  /// The `: Error:` text.
  static const String error = ': Error: ';

  /// The `Gray` text.
  static const String gray = 'Gray';

  /// The `Gray + alpha` text.
  static const String grayAlpha = 'Gray + alpha';

  /// The `Not an image FIDE can read` text.
  static const String notAnImageFideCan = 'Not an image FIDE can read';

  /// The `Interlaced` text.
  static const String interlaced = 'Interlaced';

  /// The `Resolution` text.
  static const String resolution = 'Resolution';

  /// The `Gamma` text.
  static const String gamma = 'Gamma';

  /// The `Color profile` text.
  static const String colorProfile = 'Color profile';

  /// The `Loops` text.
  static const String loops = 'Loops';

  /// The `Sizes` text.
  static const String sizes = 'Sizes';

  /// The `Camera` text.
  static const String camera = 'Camera';

  /// The `Software` text.
  static const String software = 'Software';

  /// The `Description` text.
  static const String description = 'Description';

  /// The `Copyright` text.
  static const String copyright = 'Copyright';

  /// The `Orientation` text.
  static const String orientation = 'Orientation';

  /// The `Vector` text.
  static const String vector = 'Vector';

  /// The `View box` text.
  static const String viewBox = 'View box';

  /// The `Elements` text.
  static const String elements = 'Elements';
}
