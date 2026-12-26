import 'dart:convert';
import 'dart:io';

import 'package:fcheck/fcheck.dart';
import 'package:fide/models/json_map.dart';
import 'package:fide/services/project_config_reader.dart';
import 'package:path/path.dart' as p;

part 'launch_image_checker.launch_image_slot.dart';

/// Finds the iOS launch images still Flutter's placeholder, as
/// `flutter build ipa` does after archiving: a file the launch image set
/// lists holding the very bytes `flutter create` wrote.
///
/// An analysis under evaluation, fCheck's [AppIconChecker] checking the app
/// icons alone.
class LaunchImageChecker {
  /// Creates a stateless checker.
  const LaunchImageChecker();

  /// Project-relative folder of the launch image set, the one Flutter
  /// checks.
  static const String imageSetPath =
      'ios/Runner/Assets.xcassets/LaunchImage.imageset';

  /// The version of the `Contents.json` format read, the only one Flutter
  /// checks.
  static const int _contentsVersion = 1;

  /// The scale of a slot, such as `2x`.
  static final RegExp _scale = RegExp(r'^(\d+)x$');

  /// Flutter's placeholder, one transparent pixel, the same file at every
  /// scale (package `flutter_template_images`).
  static const String placeholderBase64 =
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR4nGP6zwAAAgcB'
      'ApocMXEAAAAASUVORK5CYII=';

  /// The images the launch image set of the project at [projectPath] lists,
  /// in its order; empty when the project has no such set.
  List<LaunchImageSlot> slots(String projectPath) {
    final text = ProjectConfigReader.readOrNullSync(
      p.join(projectPath, imageSetPath, 'Contents.json'),
    );
    final contents = text == null ? null : jsonMapOf(text);
    final info = contents?['info'];
    final images = contents?['images'];
    if (info is! Map || info['version'] != _contentsVersion) return const [];
    if (images is! List) return const [];
    return [
      for (final image in images.whereType<Map>())
        if ((image['filename'], image['scale']) case (
          final String filename,
          final String scale,
        ))
          if (_scale.firstMatch(scale)?.group(1) case final factor?)
            _slot(projectPath, '$imageSetPath/$filename', int.parse(factor)),
    ];
  }

  /// The slot of the image at project-relative [filePath], drawn at
  /// [scale].
  LaunchImageSlot _slot(String projectPath, String filePath, int scale) {
    final file = File(p.join(projectPath, filePath));
    return LaunchImageSlot(
      filePath: filePath,
      scale: scale,
      file: AppIconFileInfo.read(file),
      isPlaceholder:
          file.existsSync() &&
          base64Encode(file.readAsBytesSync()) == placeholderBase64,
    );
  }
}
