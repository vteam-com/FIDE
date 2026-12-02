part of 'desktop_shell.dart';

/// The Windows [DesktopShell]: Explorer, `start` for default apps, and
/// PowerShell's `SoundPlayer` for sounds.
class WindowsDesktopShell extends DesktopShell {
  /// Creates the Windows shell launching its commands with [runner].
  const WindowsDesktopShell(super.runner);

  @override
  String get fileManagerName => 'Explorer';

  // `start` is a shell built-in; its first quoted argument is a title
  @override
  Future<void> openWithDefaultApp(String file) =>
      runner.run('cmd', ['/c', 'start', '', file]);

  @override
  Future<Process> playSound(String file) => runner.start(
    AppStrings.powershell,
    ProcessRunner.powerShellArguments(
      '(New-Object Media.SoundPlayer ${ProcessRunner.powerShellLiteral(file)})'
      '.PlaySync()',
    ),
  );

  @override
  Future<void> revealFile(String file) =>
      runner.run(AppStrings.explorer2, ['/select,$file']);

  @override
  Future<void> revealInFileManager(String directory) =>
      runner.run(AppStrings.explorer2, [directory]);
}
