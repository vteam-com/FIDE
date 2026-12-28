import 'package:fide/constants/app_strings.dart';

/// How `flutter run` builds the app it runs, with how the run is told.
enum AppRunMode {
  /// With hot reload, assertions and the debugger, slower than the app is.
  debug(
    flag: null,
    starting: RunStrings.startingDebug,
    succeeded: RunStrings.debugSucceeded,
    failedAction: RunStrings.debugFailed,
  ),

  /// As fast as the app is, its frames still measured.
  profile(
    flag: '--profile',
    starting: RunStrings.startingProfile,
    succeeded: RunStrings.profileSucceeded,
    failedAction: RunStrings.profileFailed,
  ),

  /// As shipped.
  release(
    flag: '--release',
    starting: RunStrings.startingRelease,
    succeeded: RunStrings.releaseSucceeded,
    failedAction: RunStrings.releaseFailed,
  );

  const AppRunMode({
    required this.flag,
    required this.starting,
    required this.succeeded,
    required this.failedAction,
  });

  /// What a failure says failed, before its exit code.
  final String failedAction;

  /// The `flutter run` flag picking the mode; null for its default one.
  final String? flag;

  /// The first line of the run's output.
  final String starting;

  /// The run's outcome once it ended well.
  final String succeeded;

  /// The run's outcome once it failed with [exitCode].
  String failedWith(int exitCode) =>
      AppStrings.failedWithExitCode(failedAction, exitCode);
}
