import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/models/locale_number.dart';

/// Whether the title bar's Play button can start debugging the open
/// project on [platform], the Run & Debug tab's pick, and what known
/// problem stands in the way: the project not configuring [platform], the
/// computer unable to build it, the last build failing, or errors
/// `dart analyze` found.
class DebugReadiness {
  /// Reads the readiness of debugging on [platform]: [isConfigured] when
  /// the project has [platform]'s folder, [canBuild] when the computer
  /// builds it ([cannotBuildReason] saying why not), [lastBuildFailed]
  /// when the last build failed, with the [analyzeErrors] `dart analyze`
  /// found.
  factory DebugReadiness.of(
    FlutterPlatform platform, {
    required bool isConfigured,
    required bool canBuild,
    required String cannotBuildReason,
    required bool lastBuildFailed,
    required int analyzeErrors,
  }) {
    if (!isConfigured) {
      return DebugReadiness._(
        platform,
        canStart: false,
        problem: AppStrings.debugPlatformMissing(platform.displayName),
      );
    }
    if (!canBuild) {
      return DebugReadiness._(
        platform,
        canStart: false,
        problem: cannotBuildReason.split('\n').first,
      );
    }
    return DebugReadiness._(
      platform,
      canStart: true,
      problem: lastBuildFailed
          ? AppStrings.debugLastBuildFailed
          : analyzeErrors > 0
          ? AppStrings.debugAnalyzeErrors(
              analyzeErrors.count(AppStrings.errorNoun),
            )
          : null,
    );
  }

  const DebugReadiness._(
    this.platform, {
    required this.canStart,
    required this.problem,
  });

  /// Whether a debug run can start: the project configures [platform] and
  /// the computer builds it.
  final bool canStart;

  /// The known problem the run would meet, or null when none is known.
  final String? problem;

  /// The platform debugged.
  final FlutterPlatform platform;

  /// Whether debugging should work: it can start, and no problem is known.
  bool get isReady => canStart && problem == null;

  /// What pressing Play does, then the state it starts from.
  String get tooltip => [
    AppStrings.startDebuggingOn(platform.displayName),
    problem ?? AppStrings.debugReady,
    if (!canStart) AppStrings.debugPickAnotherPlatform,
  ].join(AppStrings.factSeparator);
}
