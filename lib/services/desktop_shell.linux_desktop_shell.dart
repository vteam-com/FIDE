part of 'desktop_shell.dart';

/// The Linux (freedesktop) [DesktopShell]: the desktop's defaults through
/// `xdg-open`, and sounds through PulseAudio's `paplay` (PipeWire provides
/// it too), or ALSA's `aplay` without it.
class LinuxDesktopShell extends DesktopShell {
  /// Creates the Linux shell launching `xdg-open` with [runner].
  const LinuxDesktopShell(super.runner);

  /// The session bus tool calling the file manager's D-Bus interface.
  static const String _dbusSend = 'dbus-send';

  /// The arguments of [_dbusSend] before the file's URI: the freedesktop
  /// `FileManager1.ShowItems` call, which Nautilus, Dolphin, Nemo, Caja
  /// and Thunar answer by showing the items selected.
  static const List<String> _showItemsCall = [
    '--session',
    '--dest=org.freedesktop.FileManager1',
    '--type=method_call',
    '/org/freedesktop/FileManager1',
    'org.freedesktop.FileManager1.ShowItems',
  ];

  /// The last argument of [_showItemsCall]: no startup notification id.
  static const String _noStartupId = 'string:';

  @override
  String get fileManagerName => EditorStrings.fileManager;

  @override
  Future<void> openWithDefaultApp(String file) => _xdgOpen(file);

  @override
  Future<Process> playSound(String file) async {
    try {
      return await runner.start('paplay', [file]);
    } on ProcessException {
      return runner.start('aplay', [file]);
    }
  }

  /// Shows [file] selected through the freedesktop file manager D-Bus
  /// interface, or opens the folder holding it when no file manager
  /// answers that call.
  @override
  Future<void> revealFile(String file) async {
    try {
      final result = await runner.run(_dbusSend, [
        ..._showItemsCall,
        'array:string:${Uri.file(file)}',
        _noStartupId,
      ]);
      if (result.exitCode == 0) return;
    } on ProcessException {
      // No D-Bus tool: open the folder instead
    }
    await revealInFileManager(p.dirname(file));
  }

  @override
  Future<void> revealInFileManager(String directory) => _xdgOpen(directory);

  /// Opens [path] with `xdg-open`, failing on any exit code but 0: its 4,
  /// action failed, comes from the tool it runs (`gio open`, `kde-open`),
  /// which exits once the app starts, so only when none could.
  Future<void> _xdgOpen(String path) => _launch('xdg-open', [path]);
}
