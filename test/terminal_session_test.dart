import 'dart:async';

import 'package:fide/providers/terminal_providers.dart';
import 'package:fide/services/login_shell_environment.dart';
import 'package:fide/services/terminal_session.dart';
import 'package:flutter_pty2/flutter_pty2.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_pty.dart';

void main() {
  late List<FakePty> spawned;
  late Completer<void> spawning;
  late TerminalSession session;
  late List<String> output;

  setUp(() {
    spawned = [];
    spawning = Completer()..complete();
    session = TerminalSession(
      spawn: (options) async {
        await spawning.future;
        final pty = FakePty(options);
        spawned.add(pty);
        return pty;
      },
      environment: () async => {'PATH': '/opt/bin'},
    );
    output = [];
    session.output.listen(output.add);
  });

  tearDown(() => session.dispose());

  test('starts the shell in the folder with the login PATH', () async {
    expect(await session.start(workingDirectory: '/project'), isTrue);

    final options = spawned.single.options;
    expect(options.executable, LoginShellEnvironment.shell);
    expect(options.workingDirectory, '/project');
    final environment = options.environment as PtyInheritedEnvironment;
    expect(environment.overrides, {
      'PATH': '/opt/bin',
      'TERM': TerminalSession.terminalType,
    });
    expect(session.isRunning, isTrue);
    expect(session.workingDirectory, '/project');
  });

  test('defaults to the app folder', () async {
    await session.start();

    expect(spawned.single.options.workingDirectory, isNotEmpty);
  });

  test('decodes the shell output and sends the input', () async {
    await session.start(workingDirectory: '/project');

    spawned.single.print('héllo');
    await session.write('ls\n');
    await Future<void>.delayed(Duration.zero);

    expect(output, ['héllo']);
    expect(spawned.single.input.written, ['ls\n']);
  });

  test('write does nothing without a shell and ignores a closed one', () async {
    await session.write('ignored');
    await session.start(workingDirectory: '/project');
    spawned.single.input.closed = true;

    await session.write('lost');

    expect(spawned.single.input.written, isEmpty);
  });

  test('stop kills and closes the shell', () async {
    await session.start(workingDirectory: '/project');

    session.stop();

    expect(spawned.single.kills, 1);
    expect(spawned.single.closed, isTrue);
    expect(session.isRunning, isFalse);
    expect(session.workingDirectory, isNull);
  });

  test('a shell spawned after a stop or newer start is released', () async {
    spawning = Completer();
    final stale = session.start(workingDirectory: '/old');
    session.stop();
    spawning.complete();

    expect(await stale, isFalse);
    expect(spawned.single.kills, 1);
    expect(session.isRunning, isFalse);
  });

  test('the provider stops the shell when disposed', () async {
    final container = ProviderContainer(
      overrides: [terminalSessionProvider.overrideWithValue(session)],
    );
    expect(container.read(terminalSessionProvider), same(session));
    container.dispose();

    final real = ProviderContainer();
    expect(real.read(terminalSessionProvider), isA<TerminalSession>());
    real.dispose();
  });
}
