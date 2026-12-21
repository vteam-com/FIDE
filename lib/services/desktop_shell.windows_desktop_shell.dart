part of 'desktop_shell.dart';

/// The Windows [DesktopShell]: Explorer, `start` for default apps, and
/// PowerShell's `SoundPlayer` for sounds.
class WindowsDesktopShell extends DesktopShell {
  /// Creates the Windows shell launching its commands with [runner].
  const WindowsDesktopShell(super.runner);

  @override
  String get fileManagerName => AppStrings.explorer;

  // `start` is a shell built-in; its first quoted argument is a title.
  // Not checked: when no app opens the file, Windows says so itself
  @override
  Future<void> openWithDefaultApp(String file) =>
      runner.run('cmd', ['/c', 'start', '', file]);

  @override
  Future<Process> playSound(String file) => runner.start(
    DataKeys.powershell,
    ProcessRunner.powerShellArguments(
      '(New-Object Media.SoundPlayer ${ProcessRunner.powerShellLiteral(file)})'
      '.PlaySync()',
    ),
  );

  // Explorer exits with 1 even when it shows the file: its code says
  // nothing, so it is not checked
  @override
  Future<void> revealFile(String file) =>
      runner.run(DataKeys.explorer, ['/select,$file']);

  @override
  Future<void> revealInFileManager(String directory) =>
      runner.run(DataKeys.explorer, [directory]);
}
