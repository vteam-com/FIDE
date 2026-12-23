import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/build_failure.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:flutter_test/flutter_test.dart';

const String _root = '/Users/me/fCards';

/// The error output of fCards' macOS build that the local AI could not
/// fix: a profile missing the renewed signing certificate, among the
/// Flutter tool's stack trace and xcodebuild's warnings.
const String _signingFailure =
    '''
2026-12-23 20:32:53.647 xcodebuild[15322:33789000] [MT] IDESchemeActionsInvocationRecord: Device <IDEOSXSupportCore.IDEMacPlaceholder: 0x756422a800 (Any Mac | undefined_arch)> is missing operatingSystemVersion, operatingSystemVersionWithBuildNumber.
$_root/macos/Runner.xcodeproj: error: Provisioning profile "Mac Team Provisioning Profile: com.vteam.cards.macos" doesn't include signing certificate "Apple Development: Jane Doe (RE9LG6VJMJ)". (in target 'Runner' from project 'Runner')
warning: Couldn't resolve framework symlink for '$_root/macos/Flutter/ephemeral/Packages/.packages/tflite_core-0.12.11/TensorFlowLiteC.framework/Versions/Current' (in target 'Runner' from project 'Runner')
warning: Run script build phase 'Run Script' will be run during every build because it does not specify any outputs. (in target 'Flutter Assemble' from project 'Runner')
** BUILD FAILED **
Error: Build process failed
#0      throwToolExit (package:flutter_tools/src/base/common.dart:36:3)
#1      buildMacOS (package:flutter_tools/src/macos/build_macos.dart:354:5)
<asynchronous suspension>
#2      MacOSDevice.buildForDevice (package:flutter_tools/src/macos/macos_device.dart:70:5)
<asynchronous suspension>
#7      Future.any.onValue (dart:async/future.dart:658:5)
App failed to start
''';

void main() {
  group('BuildFailure.read', () {
    test('keeps the errors alone, relative to the project', () {
      final failure = BuildFailure.read(_signingFailure, projectPath: _root);

      expect(failure.lines, [
        'macos/Runner.xcodeproj: error: Provisioning profile "Mac Team '
            'Provisioning Profile: com.vteam.cards.macos" doesn\'t include '
            'signing certificate "Apple Development: Jane Doe (RE9LG6VJMJ)". '
            "(in target 'Runner' from project 'Runner')",
        '** BUILD FAILED **',
        'Error: Build process failed',
        'App failed to start',
      ]);
    });

    test('tells an outdated profile, fixed by code on macOS alone', () {
      final failure = BuildFailure.read(_signingFailure, projectPath: _root);

      expect(failure.cause, BuildFailureCause.signingProfileOutdated);
      expect(failure.platform, FlutterPlatform.macos);
      expect(failure.isFixedByCodeOn(FlutterPlatform.macos), isTrue);
      // iOS builds already let Xcode renew the profile
      expect(failure.isFixedByCodeOn(FlutterPlatform.ios), isFalse);
      expect(failure.isFixedByCodeOn(null), isFalse);
    });

    test('tells a missing Xcode account before the profile it hides', () {
      final failure = BuildFailure.read(
        '$_root/macos/Runner.xcodeproj: error: No Accounts: Add a new '
        'account in Accounts settings.\n$_signingFailure',
        projectPath: _root,
      );

      expect(failure.cause, BuildFailureCause.xcodeAccountMissing);
      expect(failure.isFixedByCodeOn(FlutterPlatform.ios), isTrue);
    });

    test('tells CocoaPods specs too old for a plugin', () {
      final failure = BuildFailure.read(
        "[!] CocoaPods could not find compatible versions for pod \"Foo\"\n"
        "CocoaPods's specs repository is too out-of-date to satisfy "
        'dependencies.\nError running pod install',
      );

      expect(failure.cause, BuildFailureCause.podSpecsOutdated);
      expect(failure.isFixedByCodeOn(FlutterPlatform.android), isFalse);
    });

    test('names the platform project of errors no Dart file shows', () {
      final failure = BuildFailure.read(_signingFailure, projectPath: _root);

      expect(failure.whereNote, AiStrings.aiBuildErrorsIn('macos'));
    });

    test('leaves compile errors to the AI, with no platform note', () {
      final failure = BuildFailure.read(
        'lib/main.dart:3:5: Error: Expected ";"\n'
        'Target kernel_snapshot_program failed: Exception\n'
        'macos/Runner.xcodeproj: error: Command PhaseScriptExecution failed',
      );

      expect(failure.cause, isNull);
      expect(failure.platform, isNull);
      expect(failure.whereNote, isEmpty);
    });

    test('keeps warnings when nothing else is left', () {
      const warning = 'warning: something odd';

      expect(BuildFailure.read(warning).lines, [warning]);
    });

    test('compares by its errors', () {
      expect(
        BuildFailure.read(_signingFailure),
        BuildFailure.read(_signingFailure),
      );
      expect(BuildFailure.read(''), isNot(BuildFailure.read('Error: x')));
    });
  });
}
