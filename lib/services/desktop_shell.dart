import 'dart:io';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/data_keys.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/services/process_runner.dart';
import 'package:fide/services/sound_player.dart';
import 'package:path/path.dart' as p;

part 'desktop_shell.linux_desktop_shell.dart';
part 'desktop_shell.mac_desktop_shell.dart';
part 'desktop_shell.windows_desktop_shell.dart';

/// The desktop's own file manager, file associations and sound player:
/// revealing files and folders, opening files with their default app, and
/// playing sounds.
///
/// One implementation per operating system, each launching its commands
/// through a [ProcessRunner]; [DesktopShell.forOperatingSystem] picks it.
abstract class DesktopShell implements SoundPlayer {
  /// Creates a shell launching its commands with [runner].
  const DesktopShell(this.runner);

  /// The shell of [operatingSystem], as [Platform.operatingSystem] names
  /// it; other Unix desktops get the freedesktop one of Linux.
  factory DesktopShell.forOperatingSystem(
    String operatingSystem,
    ProcessRunner runner,
  ) => switch (FlutterPlatform.fromId(operatingSystem)) {
    FlutterPlatform.macos => MacDesktopShell(runner),
    FlutterPlatform.windows => WindowsDesktopShell(runner),
    _ => LinuxDesktopShell(runner),
  };

  /// Launches the shell's commands.
  final ProcessRunner runner;

  /// Runs [executable] with [arguments] through [ProcessRunner.runChecked];
  /// throws a [ProcessException] with its error output when it exits with
  /// an error, as when it can't start, such as `open` given a file no app
  /// opens.
  Future<void> _launch(String executable, List<String> arguments) =>
      runner.runChecked(
        executable,
        arguments,
        error: (result) {
          final output = '${result.stderr}'.trim();
          return ProcessException(
            executable,
            arguments,
            output.isEmpty
                ? EditorStrings.commandExited(executable, result.exitCode)
                : output,
            result.exitCode,
          );
        },
      );

  /// Name of the file manager, for menu labels.
  String get fileManagerName;

  /// Opens [file] with the application the OS associates with its type.
  Future<void> openWithDefaultApp(String file);

  /// Shows [file] selected in the file manager.
  Future<void> revealFile(String file);

  /// Opens [directory] in the file manager.
  Future<void> revealInFileManager(String directory);
}
