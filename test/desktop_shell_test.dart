import 'dart:io';

import 'package:fide/services/desktop_shell.dart';
import 'package:fide/services/process_runner.dart';
import 'package:flutter_test/flutter_test.dart';

/// Records each command line instead of running it.
class RecordingRunner extends ProcessRunner {
  final List<String> commands = [];

  @override
  Future<ProcessResult> run(
    String executable,
    List<String> arguments, {
    String? workingDirectory,
    bool runInShell = false,
    Map<String, String> environment = const {},
  }) async {
    if (missing.contains(executable)) {
      throw ProcessException(executable, arguments, 'No such file');
    }
    commands.add([executable, ...arguments].join(' '));
    final failed = failing.contains(executable);
    return ProcessResult(
      0,
      exitCodes[executable] ?? (failed ? 1 : 0),
      '',
      failed ? 'No application' : '',
    );
  }

  @override
  Future<Process> start(
    String executable,
    List<String> arguments, {
    String? workingDirectory,
    bool runInShell = false,
    ProcessStartMode mode = ProcessStartMode.normal,
  }) async {
    if (missing.contains(executable)) {
      throw ProcessException(executable, arguments, 'No such file');
    }
    commands.add([executable, ...arguments].join(' '));
    return Process.start('true', const []);
  }

  /// Executables [run] and [start] fail to find.
  final Set<String> missing = {};

  /// Executables [run] runs, exiting with an error.
  final Set<String> failing = {};

  /// The exit code [run] gives each executable listed, else 0.
  final Map<String, int> exitCodes = {};
}

void main() {
  late RecordingRunner runner;

  setUp(() => runner = RecordingRunner());

  /// Runs every shell action of [operatingSystem]'s shell on sample paths.
  Future<DesktopShell> exercise(String operatingSystem) async {
    final shell = DesktopShell.forOperatingSystem(operatingSystem, runner);
    await shell.openWithDefaultApp('/p/a.png');
    await shell.revealFile('/p/a.png');
    await shell.revealInFileManager('/p');
    await shell.playSound("/p/it's.wav");
    return shell;
  }

  test('macOS uses Finder through open', () async {
    final shell = await exercise('macos');
    expect(shell, isA<MacDesktopShell>());
    expect(shell.fileManagerName, 'Finder');
    expect(runner.commands, [
      'open /p/a.png',
      'open -R /p/a.png',
      'open /p',
      "afplay /p/it's.wav",
    ]);
  });

  test('Windows uses Explorer and start', () async {
    final shell = await exercise('windows');
    expect(shell, isA<WindowsDesktopShell>());
    expect(shell.fileManagerName, 'Explorer');
    expect(runner.commands, [
      'cmd /c start  /p/a.png',
      'explorer /select,/p/a.png',
      'explorer /p',
      'powershell -NoProfile -NonInteractive -Command '
          "(New-Object Media.SoundPlayer '/p/it''s.wav').PlaySync()",
    ]);
  });

  test('Linux and other desktops use xdg-open, selecting the file revealed '
      'through the file manager D-Bus call', () async {
    for (final os in ['linux', 'fuchsia']) {
      runner.commands.clear();
      final shell = await exercise(os);
      expect(shell, isA<LinuxDesktopShell>());
      expect(shell.fileManagerName, 'File Manager');
      expect(runner.commands, [
        'xdg-open /p/a.png',
        'dbus-send --session --dest=org.freedesktop.FileManager1 '
            '--type=method_call /org/freedesktop/FileManager1 '
            'org.freedesktop.FileManager1.ShowItems '
            'array:string:file:///p/a.png string:',
        'xdg-open /p',
        "paplay /p/it's.wav",
      ]);
    }
  });

  test('Linux reveals the folder without the D-Bus tool', () async {
    runner.missing.add('dbus-send');
    await DesktopShell.forOperatingSystem('linux', runner).revealFile('/p/a');
    expect(runner.commands, ['xdg-open /p']);
  });

  test('Linux plays with aplay without PulseAudio', () async {
    runner.missing.add('paplay');
    await DesktopShell.forOperatingSystem('linux', runner).playSound('/a.wav');
    expect(runner.commands, ['aplay /a.wav']);
  });

  test(
    'an open command exiting with an error throws, with its output',
    () async {
      runner.failing.add('open');
      await expectLater(
        DesktopShell.forOperatingSystem(
          'macos',
          runner,
        ).openWithDefaultApp('/p/a.xyz'),
        throwsA(
          isA<ProcessException>()
              .having((e) => e.message, 'message', 'No application')
              .having((e) => e.errorCode, 'errorCode', 1),
        ),
      );
    },
  );

  test('Linux fails on any xdg-open error', () async {
    final shell = DesktopShell.forOperatingSystem('linux', runner);
    runner.exitCodes['xdg-open'] = 3;
    await expectLater(
      shell.openWithDefaultApp('/p/a.png'),
      throwsA(isA<ProcessException>()),
    );
    // Its tool failing: no app opens the file
    runner.exitCodes['xdg-open'] = 4;
    await expectLater(
      shell.openWithDefaultApp('/p/a.png'),
      throwsA(isA<ProcessException>()),
    );
  });
}
