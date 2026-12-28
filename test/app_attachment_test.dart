import 'dart:async';
import 'dart:io';

import 'package:fide/services/app_attachment.dart';
import 'package:fide/services/app_session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';

/// A session recording how many times it is closed.
class _Session implements AppSession {
  final StreamController<int> events = StreamController<int>.broadcast();

  int closed = 0;

  @override
  Future<void> dispose() async => closed++;
}

void main() {
  late AppAttachment<_Session> app;
  late List<_Session> attached;
  late List<int> heard;
  var detached = 0;

  setUp(() {
    app = AppAttachment(Logger('test'), () {});
    attached = [];
    heard = [];
    detached = 0;
  });

  Future<void> attach(Future<_Session>? Function() connect) => app.attach(
    onDetached: () => detached++,
    connect: connect,
    listen: (session) => [session.events.stream.listen(heard.add)],
    onAttached: attached.add,
  );

  test('holds the last session, the one before closed and no longer '
      'heard', () async {
    final first = _Session();
    final second = _Session();
    await attach(() async => first);
    await attach(() async => second);
    first.events.add(1);
    second.events.add(2);
    await pumpEventQueue();

    expect(app.session, second);
    expect(first.closed, 1);
    expect(second.closed, 0);
    expect(heard, [2]);
  });

  test('a session connecting as a newer attach or a dispose comes is '
      'closed, never held', () async {
    final slow = Completer<_Session>();
    final slower = Completer<_Session>();
    final late = _Session();
    final later = _Session();
    final first = attach(() => slow.future);
    await pumpEventQueue();
    final second = attach(() => slower.future);
    await pumpEventQueue();
    slow.complete(late);
    await first;
    await app.dispose();
    slower.complete(later);
    await second;

    expect(app.session, isNull);
    expect(attached, isEmpty);
    expect(late.closed, 1);
    expect(later.closed, 1);
  });

  test('holds none without an app, or with one it can not reach', () async {
    await attach(() async => _Session());
    await attach(() => null);
    expect(app.session, isNull);
    await attach(() async => throw const SocketException('refused'));

    expect(app.session, isNull);
    expect(attached, hasLength(1));
    expect(detached, 3);
  });
}
