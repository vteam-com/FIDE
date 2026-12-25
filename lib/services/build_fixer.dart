import 'dart:io';

import 'package:fide/constants/data_keys.dart';
import 'package:fide/models/build_failure.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/services/desktop_shell.dart';
import 'package:fide/services/flutter_build_service.dart';
import 'package:fide/services/process_runner.dart';
import 'package:path/path.dart' as p;

/// Runs the fix of a failed build's [BuildFailureCause] on a platform,
/// one no code change makes, streaming the commands' output as a build
/// does: opens the platform's project in Xcode through the desktop, as
/// Open in Default App does, renews the signing with xcodebuild, or
/// installs the pods updating their specs. Holds no wording: the caller
/// tells how it went from the exit code.
class BuildFixer {
  /// Creates a fixer launching its commands through [_runner] and opening
  /// the project with [_shell].
  const BuildFixer(this._runner, this._shell);

  final ProcessRunner _runner;

  final DesktopShell _shell;

  /// The Xcode workspace a platform folder holds once it uses CocoaPods.
  static const String _workspace = 'Runner.xcworkspace';

  /// The Xcode project of a platform folder.
  static const String _project = 'Runner.xcodeproj';

  /// The scheme Flutter's Xcode projects build the app with.
  static const String _scheme = 'Runner';

  /// The build configuration the signing is renewed with: automatic
  /// signing gives Debug and Release the same development profile.
  static const String _configuration = 'Debug';

  /// The xcodebuild executable.
  static const String _xcodebuild = 'xcodebuild';

  /// Runs the fix of [cause] for [platform] in the project at
  /// [projectPath], streaming its output to [output]; returns the exit
  /// code of the command it runs.
  Future<int> fix(
    String projectPath,
    BuildFailureCause cause,
    FlutterPlatform platform,
    BuildOutput output,
  ) async {
    final folder = p.join(projectPath, platform.name);
    final xcode = await _xcodeProjectIn(folder);
    final String executable;
    final List<String> arguments;
    switch (cause) {
      case BuildFailureCause.xcodeAccountMissing:
        await _shell.openWithDefaultApp(xcode);
        return 0;
      case BuildFailureCause.signingProfileOutdated:
        executable = _xcodebuild;
        arguments = _signingArguments(projectPath, platform, xcode);
      case BuildFailureCause.podSpecsOutdated:
        executable = DataKeys.pod;
        arguments = const ['install', '--repo-update'];
    }
    return _runner.stream(
      executable,
      arguments,
      workingDirectory: folder,
      runInShell: false,
      onStdout: output.onOutput,
      onStderr: output.onError,
      onStarted: output.onProcessStarted,
    );
  }

  /// The Xcode workspace in the platform [folder], else its project.
  static Future<String> _xcodeProjectIn(String folder) async {
    final workspace = p.join(folder, _workspace);
    return await Directory(workspace).exists()
        ? workspace
        : p.join(folder, _project);
  }

  /// The arguments building [platform]'s app in the project at
  /// [projectPath] from [xcode] as `flutter build` does, in the same build
  /// folders so the next build reuses what it built, letting Xcode renew
  /// the provisioning profile (`-allowProvisioningUpdates`), which
  /// Flutter's macOS build never does.
  static List<String> _signingArguments(
    String projectPath,
    FlutterPlatform platform,
    String xcode,
  ) {
    final buildFolder = p.join(projectPath, DataKeys.build, platform.name);
    final products = p.join(buildFolder, 'Build');
    return [
      if (xcode.endsWith(_workspace)) '-workspace' else '-project',
      xcode,
      '-scheme',
      _scheme,
      '-configuration',
      _configuration,
      '-derivedDataPath',
      buildFolder,
      '-destination',
      'platform=${platform.displayName}',
      'OBJROOT=${p.join(products, 'Intermediates.noindex')}',
      'SYMROOT=${p.join(products, 'Products')}',
      'COMPILER_INDEX_STORE_ENABLE=NO',
      '-quiet',
      '-allowProvisioningUpdates',
      DataKeys.build,
    ];
  }
}
