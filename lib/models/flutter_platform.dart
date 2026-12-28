import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/data_keys.dart';
import 'package:material_ui/material_ui.dart';

/// A `flutter build` the Execute panel offers for one platform: the action
/// [id] and how its card reads, and the `flutter build` [target] it
/// packages, null for the platform's default one.
typedef BuildAction = ({
  String id,
  IconData icon,
  String title,
  String description,
  List<String> details,
  String? target,
});

/// The platforms a Flutter project can target, with the metadata each part
/// of the UI needs. Declaration order is the order platforms are shown in.
///
/// Each value's [name] is the platform id Flutter uses: the `flutter build`
/// target, the project's platform folder, and the value saved in preferences.
enum FlutterPlatform {
  android(RunStrings.android, 'android'),
  ios(RunStrings.ios, 'ios'),
  web(RunStrings.web, 'chrome'),
  macos(RunStrings.macos, 'macos'),
  linux(RunStrings.linux, 'linux'),
  windows(RunStrings.windows, 'windows');

  const FlutterPlatform(this.displayName, this.deviceTarget);

  /// The `flutter build` target packaging an Android App Bundle.
  static const String appBundleTarget = 'appbundle';

  /// Names the action running the app in release mode, before the
  /// platform's name in its id.
  static const String _runAction = 'run';

  /// Names the action running the app in profile mode, before the
  /// platform's name in its id.
  static const String _profileAction = 'profile';

  /// Names the action running the app in debug mode, before the
  /// platform's name in its id.
  static const String _debugAction = 'debug';

  /// The id of this platform's [action], its own, so each platform builds
  /// and runs its app apart, such as iOS and macOS debugged at once.
  String actionIdOf(String action) => '${action}_$name';

  /// The id of the action running the app on this platform in debug mode,
  /// whose VM service its debugger attaches to.
  String get debugActionId => actionIdOf(_debugAction);

  /// The id of the action running the app on this platform in profile mode,
  /// whose VM service its frames are measured on.
  String get profileActionId => actionIdOf(_profileAction);

  /// The id of the action running the app on this platform in release
  /// mode.
  String get runActionId => actionIdOf(_runAction);

  /// Human-readable platform name.
  final String displayName;

  /// Device id passed to `flutter run -d`.
  final String deviceTarget;

  /// The device [deviceTarget] runs the app on, as named: Chrome for the
  /// web, the platform's own name elsewhere (the computer itself on the
  /// desktop, the first device found on Android and iOS).
  String get deviceName => this == web ? RunStrings.chrome : displayName;

  /// Whether [host], the desktop platform the IDE runs on (null for an
  /// unknown OS), can build this platform: web and Android build anywhere,
  /// iOS needs macOS, and desktop targets need their own OS.
  bool canBuildOn(FlutterPlatform? host) => switch (this) {
    android || web => true,
    ios => host == macos,
    macos || linux || windows => host == this,
  };

  /// How to add this platform to a project that has no folder for it.
  String get enableInstructions {
    final create = RunStrings.runInTheProjectFolderFlutter(name);
    return switch (this) {
      android => RunStrings.createRequiresAndroidStudioOrThe(create),
      ios => RunStrings.createRequiresMacOSAndXcode(create),
      web => RunStrings.ifFlutterWebIsDisabledFirst(create),
      macos ||
      linux ||
      windows => RunStrings.ifFlutterDisplayNameDesktopIsDisabled(
        displayName,
        name,
        create,
      ),
    };
  }

  /// Why [host], the desktop platform the IDE runs on (null for an unknown
  /// OS), can't build this platform, in one sentence.
  String cannotBuildOn(FlutterPlatform? host) {
    final hostName = host?.displayName ?? RunStrings.thisOperatingSystem;
    return RunStrings.youCannotBuildDisplayNameAppsFrom(displayName, hostName);
  }

  /// The `flutter build` actions the Execute panel offers for this
  /// platform: an APK and an App Bundle for Android, one build for the
  /// others.
  List<BuildAction> get buildActions => switch (this) {
    android => const [
      (
        id: 'build_apk',
        icon: Icons.phone_android_rounded,
        title: RunStrings.buildApk,
        description: RunStrings.buildAnInstallableAndroidPackage,
        details: [
          RunStrings.buildsAnAndroidAppPackage,
          RunStrings.compilesDartCodeToNative,
          RunStrings.bundlesFlutterEngineAndAssets,
          RunStrings.createsInstallableApkFile,
          RunStrings.targetsDebugOrReleaseConfigurations,
        ],
        target: null,
      ),
      (
        id: 'build_aab',
        icon: Icons.archive_rounded,
        title: RunStrings.buildAab,
        description: RunStrings.buildAndroidAppBundleFor,
        details: [
          RunStrings.buildsAnAndroidAppBundle,
          RunStrings.containsOptimizedAppBinariesFor,
          RunStrings.includesAssetsAndFlutterEngine,
          RunStrings.smallerDownloadsThroughDynamicFeature,
          RunStrings.requiredFormatForPlayStore,
        ],
        target: appBundleTarget,
      ),
    ],
    _ => [
      (
        id: actionIdOf(DataKeys.build),
        icon: Icons.build_rounded,
        // The platform's box names the platform
        title: RunStrings.build,
        description: RunStrings.buildApplicationForDisplayNamePlatform(
          displayName,
        ),
        details: [
          RunStrings.buildsTheFlutterApplicationFor,
          RunStrings.compilesDartCodeToPlatformBinaries,
          RunStrings.bundlesFlutterEngineAndPlatform,
          RunStrings.createsPlatformSpecificApplicationBundle,
          RunStrings.optimizesForTargetPlatformRequirements,
        ],
        target: null,
      ),
    ],
  };

  /// The `flutter build` arguments for [target], one of [buildTargets]
  /// (the first by default), with this platform's extra flags.
  List<String> buildArguments([String? target]) => [
    DataKeys.build,
    target ?? buildTargets.first,
    ...extraBuildArguments,
  ];

  /// The `flutter build` targets packaging this platform, the default
  /// first: Android builds an APK or an App Bundle, the others their id.
  List<String> get buildTargets => switch (this) {
    android => const ['apk', appBundleTarget],
    _ => [name],
  };

  /// Flags every `flutter build` of this platform adds: web builds skip the
  /// WebAssembly dry run, which only warns.
  List<String> get extraBuildArguments => switch (this) {
    web => const ['--no-wasm-dry-run'],
    _ => const [],
  };

  /// Bundled SVG icon for this platform.
  String get iconAsset => 'assets/platform_$name.svg';

  /// Whether this is an Apple platform, whose native dependencies come
  /// through Swift Package Manager, or the legacy CocoaPods.
  bool get isApple => this == ios || this == macos;

  /// Returns the platform with id [id], or null for an unknown id.
  static FlutterPlatform? fromId(String id) => values.asNameMap()[id];
}
