import 'dart:io';

import 'package:fcheck/fcheck.dart';
import 'package:fide/models/class_split_result.dart';
import 'package:fide/services/quick_fix_handler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'class_split_test_support.dart';
import 'test_files.dart';

/// Takes `counter_state.dart`'s State into the file at [filePath],
/// `counter.dart`.
ClassSplitResult _counterStateMerged(String filePath) => ClassSplitResult(
  files: {filePath: 'class Counter {}\n\nclass CounterState {}\n'},
  createdFiles: const [],
  gatheredStates: const ['CounterState'],
  mergedFiles: {p.join(p.dirname(filePath), 'counter_state.dart'): filePath},
);

void main() {
  final project = useTempDir('fide_fix_states_');

  setUp(() {
    for (final MapEntry(key: path, value: content) in {
      'pubspec.yaml': 'name: sample\n',
      'lib/counter.dart':
          "part 'counter_state.dart';\n\n"
          'class Counter extends StatefulWidget {}\n',
      'lib/counter_state.dart':
          "part of 'counter.dart';\n\n"
          'class CounterState extends State<Counter> {}\n',
      'test/counter_test.dart': 'CounterState? state;\n',
      'lib/dial.dart':
          "import 'dial_state.dart';\n\n"
          'class Dial extends StatefulWidget {}\n',
      'lib/dial_state.dart':
          "import 'dial.dart';\n\n"
          'class _DialState extends State<Dial> {}\n',
    }.entries) {
      writeFile(p.join(project().path, path), content);
    }
  });

  test('tidies the States of each widget file, deleting the part files it '
      'empties, and says which it left: one in another library', () async {
    final splitter = FakeSplitter(_counterStateMerged);

    final outcome = await FixStatesHandler(diskSplitWriter(splitter)).run(
      QuickFixRequest(
        projectPath: project().path,
        analyze: () async => AnalyzeFolder(project()).analyze(),
        confirm: (_) async => true,
      ),
    );

    expect(splitter.planned, [('counter.dart', true)]);
    expect(
      File(p.join(project().path, 'lib', 'counter_state.dart')).existsSync(),
      isFalse,
    );
    expect(
      outcome!.changedFiles.map(p.basename),
      unorderedEquals(['counter.dart', 'counter_state.dart']),
    );
    expect(
      outcome.summary,
      'Moved CounterState beside its widget; left dial_state.dart: '
      '_DialState is in another library than Dial; move it by hand',
    );
  });
}
