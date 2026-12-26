import 'dart:convert';
import 'dart:io';

import 'package:fide/services/launch_image_checker.dart';
import 'package:path/path.dart' as p;

import 'test_files.dart';

/// The launch images `flutter create` lists, by scale.
const Map<String, String> _launchImages = {
  '1x': 'LaunchImage.png',
  '2x': 'LaunchImage@2x.png',
  '3x': 'LaunchImage@3x.png',
};

/// Writes the iOS launch image set `flutter create` does, its placeholder
/// at every scale, in the project at [projectPath]; its `Contents.json` of
/// format [version].
void writeLaunchImages(String projectPath, {int version = 1}) {
  final folder = p.join(projectPath, LaunchImageChecker.imageSetPath);
  writeFile(
    p.join(folder, 'Contents.json'),
    jsonEncode({
      'images': [
        for (final MapEntry(key: scale, value: file) in _launchImages.entries)
          {'idiom': 'universal', 'filename': file, 'scale': scale},
      ],
      'info': {'version': version, 'author': 'xcode'},
    }),
  );
  for (final file in _launchImages.values) {
    File(p.join(folder, file))
        .writeAsBytesSync(base64Decode(LaunchImageChecker.placeholderBase64));
  }
}
