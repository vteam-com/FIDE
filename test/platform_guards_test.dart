import 'package:fide/models/dart_parse.dart';
import 'package:fide/services/platform_guards.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  /// The lines of [code] ending with `// dead`, 1-based.
  Set<int> deadIn(String code) => {
    for (final (index, line) in code.split('\n').indexed)
      if (line.endsWith('// dead')) index + 1,
  };

  /// Checks the lines never run on macOS are those [code] marks.
  void check(String code) {
    final lines = [for (var i = 1; i <= code.split('\n').length; i++) i];
    expect(
      PlatformGuards.unreachable(
        parseDart(code).unit,
        lines,
        operatingSystem: 'macos',
      ),
      deadIn(code),
    );
  }

  test('finds what follows a branch this system always leaves by, and the '
      'private functions only it calls', () {
    check('''
int decode() {
  if (Platform.isMacOS || Platform.isIOS) {
    return 1;
  }
  return _convert(); // dead
}

int _convert() { // dead
  return _read(); // dead
} // dead

int _read() => 2; // dead
''');
  });

  test('finds the branch a condition rules out', () {
    check('''
void run() {
  if (!Platform.isMacOS)
    stop(); // dead
  else
    start();
  final path = kIsWeb && isReady()
      ? web() // dead
      : local();
}
''');
  });

  test('keeps code depending on more than the system', () {
    check('''
int decode(bool fast) {
  if (Platform.isMacOS && fast) {
    return 1;
  }
  return _convert();
}

int _convert() => 2;

int _unused() => 3;
''');
  });

  test('keeps a private function another file of the library may call', () {
    check('''
part 'other.dart';

int decode() {
  if (Platform.isMacOS) return 1;
  return _convert(); // dead
}

int _convert() => 2;
''');
  });
}
