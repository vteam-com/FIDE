import 'dart:io';

import 'package:fide/services/launch_image_checker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;

import 'launch_image_files.dart';
import 'test_files.dart';

void main() {
  final project = useTempDir('fide_launch_');

  /// The slots found in the project.
  List<LaunchImageSlot> slots() =>
      const LaunchImageChecker().slots(project().path);

  test("tells Flutter's placeholder at every scale", () {
    writeLaunchImages(project().path);

    expect(slots().map((slot) => slot.scale), [1, 2, 3]);
    expect(slots().every((slot) => slot.isPlaceholder), isTrue);
  });

  test("the app's own image is no placeholder, nor a missing one", () {
    writeLaunchImages(project().path);
    final folder = p.join(project().path, LaunchImageChecker.imageSetPath);
    File(p.join(folder, 'LaunchImage.png'))
        .writeAsBytesSync(img.encodePng(img.Image(width: 1, height: 1)));
    File(p.join(folder, 'LaunchImage@2x.png')).deleteSync();

    expect(slots().map((slot) => slot.isPlaceholder), [false, false, true]);
    expect(slots()[1].file, isNull);
  });

  test('nothing to check without a set, or in a format unknown', () {
    expect(slots(), isEmpty);
    writeLaunchImages(project().path, version: 2);
    expect(slots(), isEmpty);
    writeFile(
      p.join(project().path, LaunchImageChecker.imageSetPath, 'Contents.json'),
      'text',
    );
    expect(slots(), isEmpty);
  });
}
