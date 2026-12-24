// ignore: fcheck_hardcoded_strings

part of 'app_strings.dart';

/// Text of the Packages tab: the project's packages, their updates, health and
/// risks, CocoaPods, the SDK constraints and Disk Usage.
class PackageStrings {
  PackageStrings._();

  /// The `Reading where the project uses it…` text.
  static const String readingPackageUsage =
      'Reading where the project uses it…';

  /// How `flutter pub outdated` says a newer version can't resolve with the
  /// other dependencies: the `may not be mutually compatible` text.
  static const String mayNotBeMutuallyCompatible =
      'may not be mutually compatible';

  /// The `Inline` text.
  static const String inline = 'Inline';

  /// The tooltip of Inline, copying the code the project uses from the
  /// package [name] into [folder], relative to the project.
  static String inlineTooltip(String name, String folder) =>
      'Copy the code the project uses from $name into $folder, with its '
      'license, then remove the package';

  /// How many files, [files] counted in the user's locale, use a package.
  static String usedIn(String files) => 'Used in $files';

  /// The `Run 'flutter pub get' to resolve the dependencies and write 'pubspec.lock'; commit it so every build uses the same package versions.` text.
  static const String lockFileGuidance =
      'Run `flutter pub get` to resolve the dependencies and write `pubspec.lock`; commit it so every build uses the same package versions.';

  /// The `Still on CocoaPods` text.
  static const String stillOnCocoapods = 'Still on CocoaPods';

  /// The `Every dependency constraint in pubspec.yaml rises to its latest resolvable version, then flutter pub get runs. Packages still on CocoaPods afterwards need a replacement.` text.
  static const String upgradePackagesConfirm =
      'Every dependency constraint in pubspec.yaml rises to its latest resolvable version, then flutter pub get runs. Packages still on CocoaPods afterwards need a replacement.';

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

  /// The button pruning the pub cache.
  static const String removeUnused = 'Remove Unused';

  /// The title of the task pruning the pub cache.
  static const String removeUnusedPackages = 'Remove Unused Packages';

  /// What [removeUnused] failed to do.
  static const String removeTheUnusedPackages = 'remove the unused packages';

  /// What upgrading packages failed to do.
  static const String upgradeThePackages = 'upgrade the packages';

  /// What removing packages failed to do.
  static const String removeThePackages = 'remove the packages';

  /// The outcome of an upgrade finding nothing to raise.
  static const String packagesAtLatestResolvable =
      'Every package is at its latest resolvable version';

  /// The outcome of an upgrade raising [package] alone, to [version].
  static String upgradedPackage(String package, String version) =>
      'Upgraded $package to $version';

  /// The outcome of an upgrade raising several packages, [count] of them
  /// (`3 packages`).
  static String upgradedPackages(String count) => 'Upgraded $count';

  /// The outcome of a removal finding nothing to remove.
  static const String noPackageToRemove = 'No package to remove';

  /// The outcome of a removal of the [packages] listed.
  static String removedPackages(String packages) => 'Removed $packages';

  /// The failure of a change to [file], pubspec.yaml or its overrides,
  /// pub can't resolve, with its [summary].
  static String pubCouldNotResolve(String file, String summary) =>
      'Pub could not resolve the dependencies, so $file is unchanged: '
      '$summary';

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

  /// The Packages tab's Upgrade All.
  static const String upgradeAll = 'Upgrade All';

  /// What [upgradeAll] does.
  static const String upgradeAllTooltip =
      'Raise every constraint to its latest resolvable version';

  /// The Packages tab's loading message.
  static const String checkingPubDev = 'Checking pub.dev for newer versions…';

  /// The Packages tab's check, as a failure names it.
  static const String checkThePackages = 'check the packages';

  /// The heading of the Packages tab's findings shared, for [project].
  static String packagesOf(String project) => 'Packages of $project';

  /// The Packages tab's box of dead packages.
  static const String deadPackages = 'Dead Packages';

  /// The Packages tab's box of packages to review.
  static const String toReview = 'To Review';

  /// The Packages tab's box of packages whose latest version something
  /// holds back.
  static const String heldBack = 'Held Back';

  /// The Packages tab's box of packages up to date.
  static const String upToDate = 'Up to Date';

  /// The heading of a project's dependencies.
  static const String dependencies = 'Dependencies';

  /// The heading of a project's dev dependencies.
  static const String devDependencies = 'Dev Dependencies';

  /// The tag of an upgrade breaking semantic versioning.
  static const String breaking = 'Breaking';

  /// Raising a package's constraint.
  static const String upgrade = 'Upgrade';

  /// The tooltip of Remove on the dead package [name].
  static String removeFromPubspec(String name) =>
      'Remove $name from pubspec.yaml';

  /// The tooltip of Upgrade on [name], raised to [version].
  static String raiseInPubspec(String name, String version) =>
      'Raise $name to $version in pubspec.yaml';

  /// The first step of removing the package [name].
  static String removingPackage(String name) =>
      'Removing $name and running flutter pub get…';

  /// The first step of inlining the package [name].
  static String planningCopyOf(String name) => 'Planning the copy of $name…';

  /// The first step of upgrading the package [name] to [version].
  static String raisingPackage(String name, String version) =>
      'Raising $name to $version and running flutter pub get…';

  /// The title of [action] run on the package [name].
  static String actionOn(String action, String name) => '$action $name';

  /// The `inline {name}` text, given its values.
  static String inlineName(String name) => 'inline $name';

  /// The `pubspec.lock records the oldest Dart and Flutter SDKs eve…` text.
  static const String pubspecLockRecordsTheOldest =
      'pubspec.lock records the oldest Dart and Flutter SDKs every '
      'package the app locks accepts, transitive ones included: the '
      'oldest the app builds with. A lower bound in pubspec.yaml under '
      'that claims support the app does not have, and runs its own '
      'code at an older language version than it could. Raise the '
      'bound of `environment:` to what the packages need; `dart '
      'analyze` may then report lints of the newer language version.';

  /// The `Without lint rules, 'dart analyze' reports only errors an…` text.
  static const String withoutLintRulesDartAnalyze =
      'Without lint rules, `dart analyze` reports only errors and '
      'warnings: none of the best practices the Dart and Flutter teams '
      'recommend is checked, and the quality score misses them. Add '
      '`flutter_lints` (or `lints` for plain Dart) as a dev dependency '
      'and include its rules in `analysis_options.yaml`, as `flutter '
      'create` does; `dart fix` then fixes most of what they report.';

  /// The `Missing pubspec.lock` text.
  static const String missingPubspecLock = 'Missing pubspec.lock';

  /// The `SDK constraint below what the packages need` text.
  static const String sdkConstraintBelowWhatThe =
      'SDK constraint below what the packages need';

  /// The `No lint rules` text.
  static const String noLintRules = 'No lint rules';

  /// The `{count} large files` text, given its values.
  static String countLargeFiles(int count) => '$count large files';

  /// The `Swift Package Manager is turned off` text.
  static const String swiftPackageManagerIsTurned =
      'Swift Package Manager is turned off';

  /// The `{packages} still on CocoaPods` text, given its values.
  static String packagesStillOnCocoaPods(String packages) =>
      '$packages still on CocoaPods';

  /// The `{pods} added by hand` text, given its values.
  static String podsAddedByHand(String pods) => '$pods added by hand';

  /// The `Pod added by hand` text.
  static const String podAddedByHand = 'Pod added by hand';

  /// The `CocoaPods still set up for {podPlatforms}` text, given its values.
  static String cocoaPodsStillSetUpForPodPlatforms(String podPlatforms) =>
      'CocoaPods still set up for $podPlatforms';

  /// The `{packageName} {version}, through {introducedBy}` text, given its values.
  static String packageNameVersionThroughIntroducedBy(
    String packageName,
    String version,
    String? introducedBy,
  ) => '$packageName $version, through $introducedBy';

  /// The `Dead packages` text.
  static const String deadPackagesHeading = 'Dead packages';

  /// The `To review` text.
  static const String toReviewHeading = 'To review';

  /// The `breaking release` text.
  static const String breakingRelease = 'breaking release';

  /// The `Weak packages` text.
  static const String weakPackages = 'Weak packages';

  /// The heading of the packages held back, in the findings shared.
  static const String heldBackHeading = 'Held back';

  /// The `Complex dependency` text.
  static const String complexDependency = 'Complex dependency';

  /// The `{packages} scoring under {weakPackageScore}: aging or sta…` text, given its values.
  static String weakPackagesScoringUnder(
    String packages,
    String weakPackageScore,
  ) =>
      '$packages scoring under $weakPackageScore: aging or stale, and '
      'short of pub points';

  /// The `{packages} discontinued, retracted or under a security ad…` text, given its values.
  static String packagesDiscontinuedRetractedOrUnderA(String packages) =>
      '$packages discontinued, retracted or under a security advisory';

  /// The `{title}: {packages} nothing imports` text, given its values.
  static String titlePackagesNothingImports(String title, String packages) =>
      '$title: $packages nothing imports';

  /// The `dev dependency` text.
  static const String devDependency = 'dev dependency';

  /// A regular dependency, counted.
  static const String dependencyNoun = 'dependency';

  /// [dependencyNoun]'s plural.
  static const String dependenciesNoun = 'dependencies';

  /// The center view drawing the project's package dependency graph.
  static const String packageDependencies = 'Package Dependencies';

  /// Shown when the project declares no package to draw.
  static const String noDependencies = 'No dependencies';

  /// Shown while the package dependency graph is drawn.
  static const String drawingPackageDependencies =
      'Drawing the package dependencies…';

  /// What failed when the package dependency graph can't be drawn.
  static const String drawThePackageDependencies =
      'draw the package dependencies';

  /// The `plugin bundling no native library` text.
  static const String pluginBundlingNoNativeLibrary =
      'plugin bundling no native library';

  /// The `No file of the project imports it, and its native code bu…` text.
  static const String noFileOfTheProject =
      'No file of the project imports it, and its native code bundles '
      'no library: it only answers its own Dart API';

  /// The `No file of the project imports it, and no tool runs it` text.
  static const String noFileImportsItNoToolRunsIt =
      'No file of the project imports it, and no tool runs it';

  /// The `Flutter` text.
  static const String flutter = 'Flutter';

  /// The `No release in {relativeTime}` text, given its values.
  static String noReleaseInRelativeTime(String relativeTime) =>
      'No release in $relativeTime';

  /// The `{points} pub points` text, given its values.
  static String pointsPubPoints(String points) => '$points pub points';

  /// The `Released {whenValue}` text, given its values.
  static String releasedWhenValue(String whenValue) => 'Released $whenValue';

  /// The `{publisher} publisher` text, given its values.
  static String publisherPublisher(String publisher) => '$publisher publisher';

  /// The `{compact} likes` text, given its values.
  static String compactLikes(String compact) => '$compact likes';

  /// The `Dart {dart}+` text, given its values.
  static String dartDart(Object dart) => 'Dart $dart+';

  /// The `Flutter {flutter}+` text, given its values.
  static String flutterFlutter(Object flutter) => 'Flutter $flutter+';

  /// The `uses {version} from {whenValue}` text, given its values.
  static String usesVersionFromWhenValue(String version, String whenValue) =>
      'uses $version from $whenValue';

  /// The `A security advisory affects {name} {current}` text, given its values.
  static String aSecurityAdvisoryAffectsNameCurrent(
    String name,
    String? current,
  ) => 'A security advisory affects $name $current';

  /// The `{name} {current} was retracted by its authors` text, given its values.
  static String nameCurrentWasRetractedByIts(String name, String? current) =>
      '$name $current was retracted by its authors';

  /// The `{name} is discontinued` text, given its values.
  static String nameIsDiscontinued(String name) => '$name is discontinued';

  /// The `{name} is discontinued, replaced by {replacedBy}` text, given its values.
  static String discontinuedReplacedBy(String name, String? replacedBy) =>
      '$name is discontinued, replaced by $replacedBy';

  /// The `{gapName}: pubspec.yaml allows {declared}, the packages n…` text, given its values.
  static String sdkGapLine(String gapName, String declared, Object needed) =>
      '$gapName: pubspec.yaml allows $declared, the packages need '
      '$needed or later';

  /// The `read where it is used` text.
  static const String readWhereItIsUsed = 'read where it is used';

  /// The `{namesCount} of its {names}` text, given its values.
  static String namesCountOfItsNames(int namesCount, String names) =>
      '$namesCount of its $names';

  /// The `reaching {reachedLines} of its {lines}` text, given its values.
  static String reachingReachedLinesOfItsLines(
    int reachedLines,
    String lines,
  ) => 'reaching $reachedLines of its $lines';

  /// The `{resolvable} is a breaking release: its changes may need…` text, given its values.
  static String resolvableIsABreakingReleaseIts(String? resolvable) =>
      '$resolvable is a breaking release: its changes may need code '
      'changes';

  /// The `{latest} {mayNotBeMutuallyCompatible} with the other depe…` text, given its values.
  static String latestMayNotBeMutuallyCompatibleWithTheOtherDependencies(
    String? latest,
    String mayNotBeMutuallyCompatible,
    String name,
    String? resolvable,
  ) =>
      '$latest $mayNotBeMutuallyCompatible with the other '
      'dependencies, which keep $name at $resolvable';

  /// The `Reading the changelog…` text.
  static const String readingTheChangelog = 'Reading the changelog…';

  /// The `read the changelog` text.
  static const String readTheChangelog = 'read the changelog';

  /// The `{packageName} has no changelog` text, given its values.
  static String packageNameHasNoChangelog(String packageName) =>
      '$packageName has no changelog';

  /// The `Versions {current} and {target} are not semantic versions` text, given its values.
  static String versionsCurrentAndTargetAreNot(String current, String target) =>
      'Versions $current and $target are not semantic versions';

  /// The `The changelog names no release after {current}` text, given its values.
  static String theChangelogNamesNoReleaseAfter(String current) =>
      'The changelog names no release after $current';

  /// The `Could not check for updates` text.
  static const String couldNotCheckForUpdates = 'Could not check for updates';

  /// The `Checking for updates…` text.
  static const String checkingForUpdates = 'Checking for updates…';

  /// The `{deadPackages}: nothing uses {dead}` text, given its values.
  static String deadPackagesNothingUsesDead(String deadPackages, String dead) =>
      '$deadPackages: nothing uses $dead';

  /// The `{weakPackages}: stale or short of pub points` text, given its values.
  static String weakPackagesStaleOrShortOfPub(String weakPackages) =>
      '$weakPackages: stale or short of pub points';

  /// The `{dependencies}, {localized} dev` text, given its values.
  static String dependenciesLocalizedDev(
    String dependencies,
    String localized,
  ) => '$dependencies, $localized dev';

  /// The `Packages accept {accepted}{value}` text, given its values.
  static String packagesAcceptAcceptedValue(String accepted, String value) =>
      'Packages accept $accepted$value';

  /// The `check outdated` text.
  static const String checkOutdated = 'check outdated';

  /// The `Command failed with exit code {exitCode} {error}` text, given its values.
  static String commandFailedWithExitCodeExitCode(int exitCode, String error) =>
      'Command failed with exit code $exitCode\n$error';

  /// The `Dependencies already sorted` text.
  static const String dependenciesAlreadySorted = 'Dependencies already sorted';

  /// The `Sorted dependencies in {files}` text, given its values.
  static String sortedDependenciesInFiles(String files) =>
      'Sorted dependencies in $files';

  /// The `pod deintegrate failed for {displayName}: {stderr}` text, given its values.
  static String podDeintegrateFailed(String displayName, Object? stderr) =>
      'pod deintegrate failed for $displayName: $stderr';

  /// The `its pubspec is missing` text.
  static const String itsPubspecIsMissing = 'its pubspec is missing';

  /// The `it is not a dependency of the app` text.
  static const String itIsNotADependency = 'it is not a dependency of the app';

  /// The `no file of the project imports it` text.
  static const String noFileOfTheProjectImportsIt =
      'no file of the project imports it';

  /// The `it is a plugin, with native code` text.
  static const String itIsAPluginWith = 'it is a plugin, with native code';

  /// The `it bundles assets or fonts` text.
  static const String itBundlesAssetsOrFonts = 'it bundles assets or fonts';

  /// The `it has commands` text.
  static const String itHasCommands = 'it has commands';

  /// The `it depends on {missing}, which the app does not` text, given its values.
  static String itDependsOnMissingWhichThe(String missing) =>
      'it depends on $missing, which the app does not';

  /// The `the project uses {reachedLines} of its lines, over {inlin…` text, given its values.
  static String theProjectUsesReachedLinesOfIts(
    int reachedLines,
    int inlinePackageMaxLines,
  ) =>
      'the project uses $reachedLines of its lines, over '
      '$inlinePackageMaxLines';

  /// The `its license is not MIT, BSD or Apache` text.
  static const String itsLicenseIsNotMit =
      'its license is not MIT, BSD or Apache';

  /// The `Planning the copy of {package}…` text, given its values.
  static String planningTheCopyOfPackage(String package) =>
      'Planning the copy of $package…';

  /// The `Checking the copy compiles…` text.
  static const String checkingTheCopyCompiles = 'Checking the copy compiles…';

  /// The `Inlining {package}` text, given its values.
  static String inliningPackage(String package) => 'Inlining $package';

  /// The `Writing the copy into {folder}…` text, given its values.
  static String writingTheCopyIntoFolder(String folder) =>
      'Writing the copy into $folder…';

  /// The `Removing {package} and running flutter pub get…` text, given its values.
  static String removingPackageAndRunningFlutterPub(String package) =>
      'Removing $package and running flutter pub get…';

  /// The `Fitting the copy to the project's lints…` text.
  static const String fittingTheCopyToThe =
      "Fitting the copy to the project's lints…";

  /// The `Inlined {package}: {lines} in {folder}{value}, and remove…` text, given its values.
  static String inlinedPackage(
    String package,
    String lines,
    String folder,
    String value,
  ) =>
      'Inlined $package: $lines in $folder$value, and removed it from '
      'pubspec.yaml';

  /// The `Splitting {path}…` text, given its values.
  static String splittingPath(String path) => 'Splitting $path…';

  /// The `CocoaPods is already gone` text.
  static const String cocoaPodsIsAlreadyGone = 'CocoaPods is already gone';

  /// The `CocoaPods is still needed: {issues}` text, given its values.
  static String cocoaPodsIsStillNeededIssues(String issues) =>
      'CocoaPods is still needed: $issues';

  /// The `pod deintegrate runs for {platforms}, then the Podfile, P…` text, given its values.
  static String podDeintegrateRunsForPlatformsThen(String platforms) =>
      'pod deintegrate runs for $platforms, then the Podfile, '
      'Podfile.lock, Pods and .symlinks are deleted and the CocoaPods '
      '#include lines leave the xcconfig files. Build each platform '
      'afterwards.';

  /// The `Removed CocoaPods from {platforms}: build to check` text, given its values.
  static String removedCocoaPodsFromPlatformsBuildTo(String platforms) =>
      'Removed CocoaPods from $platforms: build to check';

  /// The large-file health check's best practice.
  static const String largeFilesGuidance =
      'Files over ${AppMetric.largeFileThresholdMb} MB slow down '
      'clones and builds: compress images and media, download '
      'large data at runtime, or track them with Git LFS.';

  /// The `any version` text.
  static const String anyVersion = 'any version';

  /// The `dead package` text.
  static const String deadPackage = 'dead package';

  /// The `weak package` text.
  static const String weakPackage = 'weak package';

  /// The `, {files} split to one class each` text, given its values.
  static String filesSplitToOneClassEach(String files) =>
      ', $files split to one class each';

  /// The `These packages ship an iOS plugin without a Swift Package…` text.
  static const String thesePackagesShipAnIOS =
      'These packages ship an iOS plugin without a Swift Package '
      'Manager manifest (`ios/<package>/Package.swift` or '
      '`darwin/<package>/Package.swift`), so Flutter falls back to '
      'CocoaPods for the whole app. Apple and Flutter have moved to '
      'Swift Package Manager, and the CocoaPods trunk becomes '
      'read-only on December 2, 2026.\n\nFor each package:\n\n1. '
      'Upgrade it: newer versions often add Swift Package Manager '
      'support.\n2. When its latest version still lacks it, replace it '
      'with a maintained package that has it, or ask its maintainers.\n'
      '3. A package listed "through" another one goes away once that '
      'direct dependency is upgraded or replaced.';

  /// The `Flutter only migrates plugins: add these libraries as Swi…` text.
  static const String flutterOnlyMigratesPluginsAdd =
      'Flutter only migrates plugins: add these libraries as Swift '
      'packages in Xcode (File › Add Package Dependencies…) or through '
      'a plugin that supports Swift Package Manager, then remove them '
      'from the Podfile.';

  /// The `Flutter uses Swift Package Manager by default since 3.44…` text.
  static const String flutterUsesSwiftPackageManager =
      'Flutter uses Swift Package Manager by default since 3.44 and '
      'will stop allowing it to be turned off. Remove '
      '`enable-swift-package-manager: false` from the pubspec.';

  /// The `Every plugin supports Swift Package Manager, so CocoaPods…` text.
  static const String everyPluginSupportsSwiftPackage =
      'Every plugin supports Swift Package Manager, so CocoaPods is no '
      'longer needed. Removing it runs `pod deintegrate`, deletes the '
      'Podfile, Podfile.lock, `Pods/` and `.symlinks/`, and drops the '
      'CocoaPods `#include` lines of the `Flutter/*.xcconfig` files. '
      'Build each Apple platform afterwards: Flutter re-creates a '
      'Podfile if a plugin still needs CocoaPods.';

  /// The `Risky packages` text.
  static const String riskyPackages = 'Risky packages';

  /// The `A package with no release in a year may be losing its aut…` text.
  static const String aPackageWithNoRelease =
      'A package with no release in a year may be losing its authors; '
      'after two, it is likely unmaintained, so a bug, a security flaw '
      'or a new Flutter release may find it without a fix. Few pub '
      'points tell of missing documentation, tests, platforms or '
      'analysis findings. Each package scores out of 100 in the '
      'Packages view, its review telling its strengths and '
      'weaknesses:\n\n- Look for a maintained package doing the same '
      'job, such as one its users moved to, or a fork.\n- When the '
      'package is small, consider writing what the app uses of it into '
      'the project.\n- When none of these fits, keep it, aware of the '
      'risk.';

  /// The `A discontinued package gets no more fixes, security ones…` text.
  static const String aDiscontinuedPackageGetsNo =
      "A discontinued package gets no more fixes, security ones "
      "included; a retracted version was withdrawn by its authors for "
      "a defect; a security advisory names a known vulnerability. Each "
      "puts the app and its users at risk:\n\n- Under an advisory or "
      "retracted: upgrade the package to a version without it.\n- "
      "Discontinued: move to the package its authors name in its "
      "place, or to another maintained one, then remove it from "
      "pubspec.yaml.\n\nReview the Packages view, from the overview's "
      "Packages card, to read what each newer version changes before "
      "upgrading.";

  /// The `A package nothing imports still costs: 'pub get' download…` text.
  static const String aPackageNothingImportsStill =
      "A package nothing imports still costs: `pub get` downloads it "
      "and its dependencies, it narrows the versions pub can pick for "
      "the others, and its advisories and discontinuation are the "
      "app's to review. Remove it from pubspec.yaml.\n\nA plugin "
      "bundling a native library is never listed, even when nothing "
      "imports it: other native code may use that library, as Firebase "
      "Auth picks up the reCAPTCHA Enterprise SDK, or a package may "
      "load it through `dart:ffi`, as drift loads SQLite. A plugin "
      "listed bundles none: its native code only answers its own Dart "
      "API.\n\nEnd a dependency's line of pubspec.yaml with `# ignore: "
      "fcheck_dead_package` to keep it.";

  /// The `{compact} downloads/month` text, given its values.
  static String compactDownloadsMonth(String compact) =>
      '$compact downloads/month';

  /// The `pubspec.yaml requires {requiredValue}` text, given its values.
  static String pubspecRequires(String requiredValue) =>
      'pubspec.yaml requires $requiredValue';

  /// The `extension on {extendedType}` text, given its values.
  static String extensionOnExtendedType(Object extendedType) =>
      'extension on $extendedType';

  /// The `Invalid JSON response from flutter pub outdated: {message}` text, given its values.
  static String invalidJsonResponseFromFlutterPub(String message) =>
      'Invalid JSON response from flutter pub outdated: $message';

  /// The `pubspec.yaml not found` text.
  static const String pubspecYamlNotFound = 'pubspec.yaml not found';

  /// The `pub.dev lists no archive of {package} {version}` text, given its values.
  static String pubDevListsNoArchiveOf(String package, String version) =>
      'pub.dev lists no archive of $package $version';

  /// The `{package} is not inlined: {reason}.` text, given its values.
  static String packageIsNotInlinedReason(String package, String reason) =>
      '$package is not inlined: $reason.';

  /// The `Inlining would add a Layers issue: {message}` text, given its values.
  static String inliningWouldAddALayersIssue(String message) =>
      'Inlining would add a Layers issue: $message';

  /// The `{package} is not resolved: run pub get.` text, given its values.
  static String packageIsNotResolvedRunPub(String package) =>
      '$package is not resolved: run pub get.';

  /// Forcing a package's latest version past what holds it back.
  static const String override = 'Override';

  /// What overriding a package failed to do.
  static const String overrideThePackage = 'override the package';

  /// The tag of a package `dependency_overrides` forces.
  static const String overridden = 'Overridden';

  /// The tooltip of Override on [name], forced to [version] in the
  /// `dependency_overrides` of [file].
  static String overrideTooltip(String name, String version, String file) =>
      'Force $name $version in the dependency_overrides of $file, whatever '
      'the packages holding it back accept';

  /// The first step of overriding the package [name] with [version].
  static String overridingPackage(String name, String version) =>
      'Overriding $name with $version and running flutter pub get…';

  /// The outcome of overriding the package [name] with [version] in
  /// [file].
  static String overrodePackage(String name, String version, String file) =>
      'Overrode $name with $version in $file';

  /// A newer version, counted: `1 newer version`.
  static const String newerVersionNoun = 'newer version';

  /// How many newer versions something holds back, [count] of them
  /// (`2 newer versions`).
  static String heldBackCount(String count) => '$count held back';

  /// Who holds a package back, in its row: [holders], joined.
  static String heldBackBy(String holders) => 'held back by $holders';

  /// The [latest] version of [name] held back, which stays at [kept],
  /// heading the reasons.
  static String latestIsHeldBack(String latest, String name, String? kept) =>
      '$latest is held back, keeping $name at $kept:';

  /// The [version] a package moves to, with the [count] packages moving
  /// with it (`3 packages`), as an action names them.
  static String versionAndItsNeeds(String version, String count) =>
      '$version and the $count it needs';

  /// What upgrading a package to [version] raises with it, heading the
  /// packages listed, [count] of them.
  static String upgradeRaisesWithIt(String version, String count) =>
      'Upgrading to $version raises the $count it needs with it:';

  /// What overriding a package with [version] forces with it, heading
  /// the packages listed, [count] of them.
  static String overrideForcesWithIt(String version, String count) =>
      'Overriding with $version forces the $count it needs with it:';

  /// A cascade not followed to its end: a release's pubspec missing from
  /// pub's cache, or a package with no version to move to.
  static const String cascadeMayNeedMore =
      'Pub may name more: not every version it moves could be read';

  /// The fact of a package to review whose upgrade raises [packages]
  /// with it, in the findings shared.
  static String raisesWithIt(String packages) => 'raises $packages with it';

  /// A package's version taken from a path or Git, not pub.dev.
  static const String anotherSource = 'a path or Git';

  /// The `dependency_overrides` of [file].
  static String overridesIn(String file) => 'dependency_overrides in $file';

  /// The project's [file] asking for [constraint] of a package.
  static String fileAsksFor(String file, String constraint) =>
      '$file asks for $constraint';

  /// [holder] forcing [version] of a package.
  static String holderPins(String holder, String version) =>
      '$holder pins $version';

  /// [holder] needing [what], a package and the versions it accepts.
  static String holderNeeds(String holder, String what) =>
      '$holder needs $what';

  /// The [release] of a package needing [needs], an SDK and the versions
  /// it accepts, older than the one [installed].
  static String latestNeedsSdk(
    String release,
    String needs,
    String installed,
  ) => '$release needs $needs, and $installed is installed';

  /// The [release] of a package needing [needs], a dependency and the
  /// versions it accepts, none of which [holder] [accepts].
  static String latestNeedsHeldDependency(
    String release,
    String needs,
    String holder,
    String accepts,
  ) => '$release needs $needs, but $holder needs $accepts';
}
