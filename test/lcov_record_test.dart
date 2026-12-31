import 'package:fide/models/lcov_record.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reads the line and branch hits of each source file', () {
    final records = LcovRecord.parseAll('''
SF:lib/a.dart
DA:1,3
DA:2,0
LF:2
LH:1
BRDA:4,0,0,1
BRDA:4,0,1,0
BRDA:6,0,0,-
end_of_record
SF:lib/b.dart
DA:7,1,checksum
end_of_record
''');

    expect(records.map((record) => record.path), ['lib/a.dart', 'lib/b.dart']);
    expect(records.first.lineHits, {1: 3, 2: 0});
    expect(records.first.branchHits, {
      4: [1, 0],
      6: [0],
    });
    expect(records.last.lineHits, {7: 1});
  });

  test('adds up the hits of a file named twice', () {
    final records = LcovRecord.parseAll('''
SF:lib/a.dart
DA:1,0
DA:2,1
BRDA:3,0,0,0
end_of_record
SF:lib/a.dart
DA:1,2
BRDA:3,0,0,1
end_of_record
''');

    expect(records.single.lineHits, {1: 2, 2: 1});
    expect(records.single.branchHits, {
      3: [0, 1],
    });
  });

  test('skips a record left unfinished and lines it cannot read', () {
    final records = LcovRecord.parseAll('DA:1,1\nSF:lib/a.dart\nDA:x,1\n');

    expect(records, isEmpty);
  });

  test('writes a record as flutter test does', () {
    const lcov =
        'SF:lib/a.dart\nDA:1,3\nDA:2,0\nLF:2\nLH:1\n'
        'BRDA:1,0,0,2\nend_of_record\n';

    expect(LcovRecord.parseAll(lcov).single.toLcov('lib/a.dart'), lcov);
  });

  test('adds the hits of another run to its own lines and branches', () {
    const record = LcovRecord(
      path: 'lib/a.dart',
      lineHits: {1: 1, 2: 0},
      branchHits: {
        1: [1, 0],
      },
    );

    final sum = record.plus(
      const LcovRecord(
        path: 'lib/a.dart',
        lineHits: {2: 2, 9: 1},
        branchHits: {
          1: [0, 1],
        },
      ),
    );

    expect(sum.lineHits, {1: 1, 2: 2});
    expect(sum.branchHits, {
      1: [1, 1],
    });
  });

  test('isOf knows its file by a relative or an absolute path', () {
    bool isOf(String recorded, String file) =>
        LcovRecord(path: recorded).isOf(file, projectPath: '/app');

    expect(isOf('lib/a.dart', '/app/lib/a.dart'), isTrue);
    expect(isOf('/app/lib/a.dart', '/app/lib/a.dart'), isTrue);
    expect(isOf('lib/b.dart', '/app/lib/a.dart'), isFalse);
  });
}
