import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fide/models/breakpoints.dart';
import 'package:fide/models/debug_step.dart';
import 'package:fide/services/flutter_sdk.dart';
import 'package:fide/services/vm_debug_session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// A program counting in a loop, the line `count += step;` at [_addLine].
const String _program = '''
import 'dart:async';

void main() {
  var count = 0;
  Timer.periodic(const Duration(milliseconds: 50), (_) {
    count = add(count, 2);
  });
}

int add(int count, int step) {
  final next = count + step;
  return next;
}
''';

/// The line of `final next = count + step;` in [_program].
const int _addLine = 11;

/// The line after it, where stepping over lands.
const int _returnLine = 12;

/// Most steps over the breakpoint's line before giving up.
const int _maxSteps = 5;

void main() {
  late Directory folder;
  late String script;
  late Process process;
  late VmDebugSession session;

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('vm_debug');
    script = p.join(folder.path, 'counter.dart');
    File(script).writeAsStringSync(_program);
    process = await Process.start(FlutterSdk.dartExecutable, [
      'run',
      '--enable-vm-service=0',
      '--disable-service-auth-codes',
      script,
    ]);
    final uri = Completer<String>();
    process.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen((line) {
          final match = RegExp(r'http://\S+').firstMatch(line);
          if (match != null && !uri.isCompleted) {
            final http = Uri.parse(match.group(0)!);
            uri.complete(http.replace(scheme: 'ws', path: '/ws').toString());
          }
        });
    unawaited(process.stderr.drain<void>());
    session = await VmDebugSession.connect(await uri.future);
    addTearDown(() async {
      await session.dispose();
      process.kill();
      folder.deleteSync(recursive: true);
    });
  });

  test('pauses at a breakpoint, reads the stack and variables, evaluates '
      'and steps', () async {
    final events = StreamIterator(session.events);
    await session.setBreakpoints(const Breakpoints().toggled(script, _addLine));

    expect(await events.moveNext(), isTrue);
    expect(events.current.reason, isNotNull);

    final frames = await session.frames();
    expect(frames.first.name, 'add');
    expect(frames.first.location?.path, script);
    expect(frames.first.location?.line, _addLine);

    final variables = {
      for (final variable in await session.variables(0))
        variable.name: variable.value,
    };
    expect(variables.keys, containsAll(['count', 'step']));
    expect(variables['step'], '2');

    expect((await session.evaluate(0, 'step * 10')).value, '20');

    // Step Over may stop again within the line: step until it moves on
    var line = _addLine;
    for (var steps = 0; line == _addLine && steps < _maxSteps; steps++) {
      await session.resume(DebugStep.over);
      while (await events.moveNext()) {
        if (events.current.reason != null) break;
      }
      line = (await session.frames()).first.location?.line ?? _addLine;
    }
    expect(line, _returnLine);

    await session.setBreakpoints(const Breakpoints());
    await session.resume(DebugStep.resume);
    expect(await events.moveNext(), isTrue);
    expect(events.current.reason, isNull);
    await events.cancel();
  }, timeout: const Timeout(Duration(minutes: 1)));
}
