import 'package:fide/models/palette_entry.dart';
import 'package:fide/models/palette_search.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const root = '/project';
  const limit = 10;

  /// The command named [label].
  PaletteCommand command(String label) =>
      PaletteCommand(label: label, group: 'View', run: () {});

  final search = PaletteSearch(
    rootPath: root,
    files: const [
      '$root/lib/zoom_level.dart',
      '$root/lib/app_zoom.dart',
      '$root/lib/main.dart',
    ],
    commands: [
      command('Actual Zoom'),
      command('Zoom In'),
      command('Run & Debug'),
    ],
  );

  /// The names of what [query] finds, at most [most].
  List<String> found(String query, {int most = limit}) => [
    for (final entry in search.find(query, limit: most))
      switch (entry) {
        PaletteFile(:final path) => path.split('/').last,
        PaletteCommand(:final label) => label,
      },
  ];

  test('lists the files, then the commands, before anything is typed', () {
    expect(found(''), [
      'zoom_level.dart',
      'app_zoom.dart',
      'main.dart',
      'Actual Zoom',
      'Zoom In',
      'Run & Debug',
    ]);
  });

  test('keeps the file whose name starts with the query first, then the '
      'commands, those starting with it leading', () {
    expect(found('zoom'), [
      'zoom_level.dart',
      'Zoom In',
      'Actual Zoom',
      'app_zoom.dart',
    ]);
  });

  test('finds a command by the start of its words, in any order and case', () {
    expect(found('deb ru'), ['Run & Debug']);
    expect(found('IN zo'), ['Zoom In']);
    // Not by letters inside a word, as a file is
    expect(found('oom'), isNot(contains('Zoom In')));
  });

  test('lists no more than asked', () {
    expect(found('zoom', most: 2), ['zoom_level.dart', 'Zoom In']);
  });
}
