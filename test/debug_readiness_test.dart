import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/debug_readiness.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:flutter_test/flutter_test.dart';

/// The readiness of debugging on [platform], as the title bar reads it.
DebugReadiness _readiness({
  FlutterPlatform platform = FlutterPlatform.macos,
  bool isConfigured = true,
  bool canBuild = true,
  bool lastBuildFailed = false,
  int analyzeErrors = 0,
}) => DebugReadiness.of(
  platform,
  isConfigured: isConfigured,
  canBuild: canBuild,
  cannotBuildReason: platform.cannotBuildOn(FlutterPlatform.macos),
  lastBuildFailed: lastBuildFailed,
  analyzeErrors: analyzeErrors,
);

void main() {
  test('a configured platform the computer builds, with no known problem, '
      'is ready', () {
    final readiness = _readiness();

    expect(readiness.isReady, isTrue);
    expect(
      readiness.tooltip,
      'Start Debugging on macOS · ${RunStrings.debugReady}',
    );
  });

  test('a platform the project lacks can neither start nor is ready', () {
    final readiness = _readiness(isConfigured: false);

    expect(readiness.canStart, isFalse);
    expect(readiness.isReady, isFalse);
    expect(readiness.tooltip, contains('The project has no macOS folder'));
    expect(readiness.tooltip, contains(RunStrings.debugPickAnotherPlatform));
  });

  test("a platform the computer can't build tells why, on one line", () {
    final readiness = _readiness(
      platform: FlutterPlatform.linux,
      canBuild: false,
    );

    expect(readiness.canStart, isFalse);
    expect(readiness.problem, 'You cannot build Linux apps from macOS.');
    expect(readiness.tooltip, isNot(contains('\n')));
  });

  test('a failed build or analyzer errors still start, as known problems', () {
    final failed = _readiness(lastBuildFailed: true, analyzeErrors: 2);
    final errors = _readiness(analyzeErrors: 2);

    expect(failed.canStart, isTrue);
    expect(failed.isReady, isFalse);
    expect(failed.problem, RunStrings.debugLastBuildFailed);
    expect(errors.isReady, isFalse);
    expect(errors.problem, 'dart analyze found 2 errors');
  });
}
