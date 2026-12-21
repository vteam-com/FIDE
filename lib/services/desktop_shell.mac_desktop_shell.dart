part of 'desktop_shell.dart';

/// The macOS [DesktopShell]: Finder, through `open`, and `afplay`.
class MacDesktopShell extends DesktopShell {
  /// Creates the macOS shell launching `open` with [runner].
  const MacDesktopShell(super.runner);

  @override
  String get fileManagerName => EditorStrings.finder;

  @override
  Future<void> openWithDefaultApp(String file) =>
      _launch(DataKeys.open, [file]);

  @override
  Future<Process> playSound(String file) => runner.start('afplay', [file]);

  @override
  Future<void> revealFile(String file) => _launch(DataKeys.open, ['-R', file]);

  @override
  Future<void> revealInFileManager(String directory) =>
      _launch(DataKeys.open, [directory]);
}
