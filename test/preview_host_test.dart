import 'package:fide/services/flutter_app_session.dart';
import 'package:fide/services/preview_host.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_flutter_daemon.dart';

void main() {
  late FakeFlutterDaemon daemon;
  late PreviewHost host;

  setUp(() {
    daemon = FakeFlutterDaemon();
    host = PreviewHost(
      runner: FakeDaemonRunner(daemon),
      projectPath: '/p',
      onPreviews: (_, _) {},
      onFrame: (_) {},
      onLog: (_) {},
      onExit: (_) {},
    );
  });

  tearDown(() => host.stop());

  test('a reload before the host starts says it is not running', () async {
    expect(await host.reload(), FlutterAppSession.notRunning);
    expect(await host.restart(), FlutterAppSession.notRunning);
  });

  test('a reload and a restart of the running host succeed', () async {
    // Buffered until the session reads the tool's output
    daemon.launch();
    await host.start();

    expect(await host.reload(), isNull);
    expect(await host.restart(), isNull);
  });
}
