import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_pty2/flutter_pty2.dart';

/// Records what is written to the shell.
class FakePtyInput implements PtyInput {
  /// Each text written, in order.
  final List<String> written = [];

  /// Whether the shell's input is closed, refusing writes.
  bool closed = false;

  @override
  Future<void> flush() async {}

  @override
  PtyWriteResult tryWrite(Uint8List data) => PtyWriteResult.accepted;

  @override
  Future<void> write(Uint8List data) async {
    if (closed) throw StateError('closed');
    written.add(utf8.decode(data));
  }
}

/// A shell spawned with [options], printing only what the test feeds it
/// and recording what is written to it, killed or closed.
class FakePty implements PtySession {
  /// A shell as spawned with [options].
  FakePty(this.options);

  /// How the shell was spawned.
  final PtySpawnOptions options;

  /// The shell's output, fed by [print].
  final StreamController<Uint8List> _output = StreamController();

  @override
  final FakePtyInput input = FakePtyInput();

  /// How many times the shell was killed.
  int kills = 0;

  /// Whether the shell was closed.
  bool closed = false;

  /// Prints [text] as the shell would.
  void print(String text) => _output.add(Uint8List.fromList(utf8.encode(text)));

  @override
  Stream<Uint8List> get output => _output.stream;

  @override
  void kill() => kills++;

  @override
  Future<void> close() async => closed = true;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
