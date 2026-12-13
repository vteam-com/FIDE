import 'dart:io';
import 'dart:typed_data';

import 'package:fide/constants/core_constants.dart';
import 'package:fide/services/git_runner.dart';
import 'package:fide/services/health_checker.dart';
import 'package:fide/services/process_runner.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'disk_services.dart';

/// One byte over the large-file threshold.
const int _largeBytes =
    AppMetric.largeFileThresholdMb * AppMetric.bytesPerMegabyte + 1;

/// A git telling [carried] as the files a clone carries; null as outside
/// a repository.
class _CarriedGit extends GitRunner {
  _CarriedGit(this.carried) : super(const ProcessRunner());

  final Set<String>? carried;

  @override
  Future<Set<String>?> carriedFiles(String directory) async => carried;
}

void main() {
  late Directory project;

  setUp(() {
    project = Directory.systemTemp.createTempSync('fide_health_');
    for (final path in ['assets/model.onnx', 'voice/model.onnx', 'big.mp4']) {
      File(p.join(project.path, path))
        ..createSync(recursive: true)
        ..writeAsBytesSync(Uint8List(_largeBytes));
    }
  });

  tearDown(() => project.deleteSync(recursive: true));

  test('large files .gitignore leaves out never count, as no clone '
      'carries them', () async {
    final health = await HealthChecker(
      diskWalker,
      _CarriedGit({'big.mp4', 'voice/model.onnx', 'pubspec.yaml'}),
    ).check(project.path);

    expect(
      health.largeFiles.map((file) => file.path),
      ['big.mp4', 'voice/model.onnx']..sort(),
    );
    expect(health.largeFiles.first.bytes, _largeBytes);
  });

  test('outside a repository every large file counts', () async {
    final health = await HealthChecker(
      diskWalker,
      _CarriedGit(null),
    ).check(project.path);

    expect(health.largeFiles, hasLength(3));
  });
}
