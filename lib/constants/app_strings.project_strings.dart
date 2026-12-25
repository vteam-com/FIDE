// ignore: fcheck_hardcoded_strings

part of 'app_strings.dart';

/// Text of the screens around a project: Welcome, New Flutter Project,
/// Settings, the app menu and its updates.
class ProjectStrings {
  ProjectStrings._();

  /// What a failed update of FIDE names: `Failed to update: …`.
  static const String updateVerb = 'update';

  /// What a failed check for a newer FIDE names.
  static const String checkForNewerVersion = 'check for a newer version';

  /// Going to a wizard's next step.
  static const String next = 'Next';

  /// Opening what was made, such as a new project.
  static const String open = 'Open';

  /// The New Flutter Project wizard's title.
  static const String newFlutterProject = 'New Flutter Project';

  /// The `Project Details` text.
  static const String projectDetails = 'Project Details';

  /// The `Project Name` text.
  static const String projectName = 'Project Name';

  /// The `Enter project name` text.
  static const String enterProjectName = 'Enter project name';

  /// The `Project name will be: "{packageName}"` text, given its values.
  static String projectNameWillBePackageName(String packageName) =>
      'Project name will be: "$packageName"';

  /// The `Parent Directory` text.
  static const String parentDirectory = 'Parent Directory';

  /// The `Select parent directory` text.
  static const String selectParentDirectory = 'Select parent directory';

  /// The `Use AI-powered app generation (requires Ollama)` text.
  static const String useAiPoweredAppGeneration =
      'Use AI-powered app generation (requires Ollama)';

  /// The `App Description (AI-powered generation)` text.
  static const String appDescriptionAiPoweredGeneration =
      'App Description (AI-powered generation)';

  /// The `Describe what kind of app you want to create…` text.
  static const String describeWhatKindOfApp =
      'Describe what kind of app you want to create…';

  /// The `Appearance` text.
  static const String appearance = 'Appearance';

  /// The `Display Mode` text.
  static const String displayMode = 'Display Mode';

  /// The `Zoom` text.
  static const String zoom = 'Zoom';

  /// The `Updates` text.
  static const String updates = 'Updates';

  /// The `Keyboard Shortcuts` text.
  static const String keyboardShortcuts = 'Keyboard Shortcuts';

  /// The `{running} runs from its source code, which Git updates` text, given its values.
  static String runningRunsFromItsSourceCode(String running) =>
      '$running runs from its source code, which Git updates';

  /// The `{running}: version {version} is available` text, given its values.
  static String runningVersionVersionIsAvailable(
    String running,
    Object version,
  ) => '$running: version $version is available';

  /// The `{running} is up to date` text, given its values.
  static String runningIsUpToDate(String running) => '$running is up to date';

  /// The `Localization Settings` text.
  static const String localizationSettings = 'Localization Settings';

  /// The `Localize the App` text.
  static const String localizeTheApp = 'Localize the App';

  /// The `Support multiple languages` text.
  static const String supportMultipleLanguages = 'Support multiple languages';

  /// The `Use the default language only; localization can be added…` text.
  static const String useTheDefaultLanguageOnly =
      'Use the default language only; localization can be added later';

  /// The `Languages` text.
  static const String languages = 'Languages';

  /// The `Default Language` text.
  static const String defaultLanguage = 'Default Language';

  /// The `Welcome to {short}` text, given its values.
  static String welcomeTo(String short) => 'Welcome to $short';

  /// The `Recent Projects` text.
  static const String recentProjects = 'Recent Projects';

  /// The `Creating the Project` text.
  static const String creatingTheProject = 'Creating the Project';

  /// The `Project creation failed. Please check the errors above.` text.
  static const String projectCreationFailedPleaseCheck =
      'Project creation failed. Please check the errors above.';

  /// The `Project Creation Error` text.
  static const String projectCreationError = 'Project Creation Error';

  /// Why an update can't be installed: the [asset] downloaded for
  /// [version] holds no [app].
  static String updateHoldsNoApp(String asset, Object version, String app) =>
      '$asset of $version holds no $app';

  /// Why FIDE can't update itself: it can't write in [folder].
  static String cantWriteToUpdate(String folder) =>
      "${AppName.short} can't write in $folder: move ${AppName.short} to a "
      'folder you can write in, then update again';

  /// The `{short} {version} is available: update and restart with t…` text, given its values.
  static String appUpdateAvailable(String short, Object version) =>
      '$short $version is available: update and restart with the '
      'button atop the window, beside Settings';

  /// The `Validating Flutter project` text.
  static const String validatingFlutterProject = 'Validating Flutter project';

  /// The `Loading project structure` text.
  static const String loadingProjectStructure = 'Loading project structure';

  /// The `Setting up file system watcher` text.
  static const String settingUpFileSystemWatcher =
      'Setting up file system watcher';

  /// The `Updating application state` text.
  static const String updatingApplicationState = 'Updating application state';

  /// The `AI code generation failed:` text.
  static const String aiCodeGenerationFailed = 'AI code generation failed: ';

  /// The `Validating settings and checking dependencies…` text.
  static const String validatingSettingsAndCheckingDependencies =
      'Validating settings and checking dependencies…';

  /// The `Creating Flutter project…` text.
  static const String creatingFlutterProject = 'Creating Flutter project…';

  /// The `Generating initial code structure…` text.
  static const String generatingInitialCodeStructure =
      'Generating initial code structure…';

  /// The `Initializing Git repository…` text.
  static const String initializingGitRepository =
      'Initializing Git repository…';

  /// The `Final verification and cleanup…` text.
  static const String finalVerificationAndCleanup =
      'Final verification and cleanup…';

  /// The `Dependencies validated successfully` text.
  static const String dependenciesValidatedSuccessfully =
      'Dependencies validated successfully';

  /// The `Flutter project created successfully` text.
  static const String flutterProjectCreatedSuccessfully =
      'Flutter project created successfully';

  /// The `Localization skipped` text.
  static const String localizationSkipped = 'Localization skipped';

  /// The `Localization setup completed` text.
  static const String localizationSetupCompleted =
      'Localization setup completed';

  /// The `AI not available, using default structure` text.
  static const String aiNotAvailableUsingDefault =
      'AI not available, using default structure';

  /// The `AI-generated project files completed` text.
  static const String aiGeneratedProjectFilesCompleted =
      'AI-generated project files completed';

  /// The `AI generation timed out` text.
  static const String aiGenerationTimedOut = 'AI generation timed out';

  /// The `AI code generation failed, using defaults` text.
  static const String aiCodeGenerationFailedUsing =
      'AI code generation failed, using defaults';

  /// The `Git not available, skipped` text.
  static const String gitNotAvailableSkipped = 'Git not available, skipped';

  /// The `Git repository initialized` text.
  static const String gitRepositoryInitialized = 'Git repository initialized';

  /// The `Git initialization failed` text.
  static const String gitInitializationFailed = 'Git initialization failed';

  /// The `Project verification completed successfully` text.
  static const String projectVerificationCompletedSuccessfully =
      'Project verification completed successfully';

  /// The `Flutter SDK is not installed or not available in PATH.  T…` text.
  static const String flutterSdkIsNotInstalled =
      'Flutter SDK is not installed or not available in PATH.\n\nTo '
      'install Flutter:\n\n1. Visit: '
      'https://flutter.dev/docs/get-started/install\n2. Download the '
      'Flutter SDK for your platform\n3. Extract the SDK to a location '
      '(e.g., ~/flutter)\n4. Add the flutter/bin directory to your '
      'PATH:\n   - macOS/Linux: Add to ~/.bashrc or ~/.zshrc:\n     '
      'export PATH="\$PATH:~/flutter/bin"\n   - Windows: Add to System '
      'Environment Variables\n5. Run: flutter doctor\n\nFor detailed '
      'instructions, visit: '
      'https://flutter.dev/docs/get-started/install';

  /// The `Git is not installed or not available in PATH.  To instal…` text.
  static const String gitIsNotInstalledOr =
      'Git is not installed or not available in PATH.\n\nTo install '
      'Git:\n\n• macOS: Install Xcode Command Line Tools:\n  '
      'xcode-select --install\n  Or install Git from: '
      'https://git-scm.com/download/mac\n\n• Linux (Ubuntu/Debian):\n  '
      'sudo apt-get update && sudo apt-get install git\n\n• Windows: '
      'Download from https://git-scm.com/download/win\n\nFor detailed '
      'instructions, visit: '
      'https://git-scm.com/book/en/v2/Getting-Started-Installing-Git';

  /// The `Remove from Recent Projects` text.
  static const String removeFromRecentProjects = 'Remove from Recent Projects';

  /// The `Update to {short} {version} and restart` text, given its values.
  static String updateAndRestart(String short, Object version) =>
      'Update to $short $version and restart';

  /// The `Flutter is not available. Please install Flutter and rest…` text.
  static const String flutterIsNotAvailablePlease =
      'Flutter is not available. Please install Flutter and restart '
      'FIDE.';

  /// The `Project verification failed - missing required files/dire…` text.
  static const String projectVerificationFailedMissingRequired =
      'Project verification failed - missing required files/directories';

  /// The `create Flutter project` text.
  static const String createFlutterProject = 'create Flutter project';

  /// The `Flutter create command timed out` text.
  static const String flutterCreateCommandTimedOut =
      'Flutter create command timed out';
}
