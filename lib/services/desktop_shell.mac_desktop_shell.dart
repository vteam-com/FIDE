part of 'desktop_shell.dart';

/// The macOS [DesktopShell]: Finder, through `open`, and `afplay`.
class MacDesktopShell extends DesktopShell {
  /// Creates the macOS shell launching `open` with [runner].
  const MacDesktopShell(super.runner);

  @override
  String get fileManagerName => 'Finder';

  @override
  Future<void> openWithDefaultApp(String file) =>
      runner.run(AppStrings.open, [file]);

  @override
  Future<Process> playSound(String file) => runner.start('afplay', [file]);

  @override
  Future<void> revealFile(String file) =>
      runner.run(AppStrings.open, ['-R', file]);

  @override
  Future<void> revealInFileManager(String directory) =>
      runner.run(AppStrings.open, [directory]);
}
