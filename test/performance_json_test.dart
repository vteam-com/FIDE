import 'package:fide/models/app_frame.dart';
import 'package:fide/models/rebuilt_widget.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/services/performance_json.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reads a frame, slow once either thread outlasts its time', () {
    final frame = PerformanceJson.frame({
      'number': 7,
      'startTime': 1,
      'elapsed': 30000,
      'build': 4000,
      'raster': 20000,
      'vsyncOverhead': 10,
    });

    expect(
      frame,
      const AppFrame(
        number: 7,
        build: Duration(milliseconds: 4),
        raster: Duration(milliseconds: 20),
      ),
    );
    expect(frame?.isSlow, isTrue);
    expect(
      const AppFrame(
        number: 8,
        build: Duration(milliseconds: 10),
        raster: Duration(milliseconds: 10),
      ).isSlow,
      isFalse,
    );
    expect(PerformanceJson.frame({'number': 7}), isNull);
  });

  test('reads the widgets rebuilt at the places named, one unknown or in '
      'no file left out', () {
    final data = <String, Object?>{
      'frameNumber': 3,
      'events': [1, 2, 9, 5, 2, 1],
      'locations': {
        'file:///p/lib/a.dart': {
          'ids': [1],
          'lines': [12],
          'columns': [5],
          'names': ['Text'],
        },
        'org-dartlang-app:///b.dart': {
          'ids': [2],
          'lines': [1],
          'columns': [1],
          'names': ['Row'],
        },
      },
    };

    final places = PerformanceJson.newPlaces(data);

    expect(PerformanceJson.frameNumberOf(data), 3);
    expect(PerformanceJson.rebuilt(data, places), const [
      RebuiltWidget(
        name: 'Text',
        location: SourceLocation('/p/lib/a.dart', 12, column: 5),
        count: 2,
      ),
    ]);
    expect(PerformanceJson.newPlaces({'frameNumber': 4}), isEmpty);
  });

  test('sums rebuilds per place, the most rebuilt first', () {
    RebuiltWidget at(int line, int count) => RebuiltWidget(
      name: 'Text',
      location: SourceLocation('/p/lib/a.dart', line),
      count: count,
    );

    expect(
      RebuiltWidget.total([
        [at(1, 1), at(2, 2)],
        [at(2, 3), at(3, 1)],
      ]),
      [at(2, 5), at(1, 1), at(3, 1)],
    );
  });
}
