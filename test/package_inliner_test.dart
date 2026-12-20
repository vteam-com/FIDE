import 'dart:convert';
import 'dart:io';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/class_split_result.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/services/blocking_task.dart';
import 'package:fide/services/chat_model.dart';
import 'package:fide/services/class_split_service.dart';
import 'package:fide/services/class_split_writer.dart';
import 'package:fide/services/class_splitter.dart';
import 'package:fide/services/package_inline_planner.dart';
import 'package:fide/services/package_inliner.dart';
import 'package:fide/services/process_runner.dart';
import 'package:fide/services/project_config_reader.dart';
import 'package:fide/services/project_maintenance_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'fake_code_formatter.dart';
import 'fake_source_writer.dart';

/// The stub package's files, by path in its folder.
const Map<String, String> _dots = {
  'pubspec.yaml': 'name: dots\nversion: 1.2.0\n',
  'LICENSE': 'MIT License\n\nPermission is hereby granted, free of charge\n',
  'lib/dots.dart': '''
import 'src/painter.dart';

export 'src/options.dart';

class Dots {
  final Painter painter = Painter();
}
''',
  'lib/src/options.dart': 'class DotOptions {}\n',
  'lib/src/painter.dart': 'class Painter {}\n',
};

/// The app's code using the stub package.
const String _main = '''
import 'package:dots/dots.dart';

final Dots dots = Dots();
final DotOptions options = DotOptions();
''';

/// The file the fake split of `dots.dart` creates, without the copy's
/// header.
const String _splitOut = 'painter_dots.dart';

/// What the fake pub says when it fails.
const String _pubFailed = 'pub get failed';

/// Writes [content] at [path], making its folders.
void _write(String path, String content) => File(path)
  ..createSync(recursive: true)
  ..writeAsStringSync(content);

/// Removes packages as pub would, recording each removal, or fails as
/// pub does when [fails].
class _FakeMaintenance extends ProjectMaintenanceService {
  _FakeMaintenance({this.fails = false})
    : super(const ProcessRunner(), config: const ProjectConfigReader());

  final bool fails;

  /// The packages each removal named.
  final List<List<String>> removed = [];

  @override
  Future<List<String>> removeDependencies(
    String projectPath,
    Iterable<String> names,
  ) async {
    if (fails) throw const MaintenanceException(_pubFailed);
    removed.add(names.toList());
    return names.toList();
  }
}

/// Splits `dots.dart` by writing [_splitOut] beside it, unheaded, and
/// throws what [refusals] holds for the other files, by file name.
class _FakeSplitter extends ClassSplitWriter {
  _FakeSplitter([this.refusals = const {}])
    : super(
        ClassSplitService(() async => '', const FakeCodeFormatter()),
        (moves, edit) => edit(),
      );

  final Map<String, Object> refusals;

  /// The files asked to split, by name.
  final List<String> asked = [];

  @override
  Future<ClassSplitResult> split({
    required String projectPath,
    required String filePath,
    bool statesOnly = false,
    AiCancelToken? cancel,
  }) async {
    final name = p.basename(filePath);
    asked.add(name);
    if (refusals[name] case final refusal?) throw refusal;
    if (name != 'dots.dart') {
      throw const ClassSplitException('One class already');
    }
    final created = p.join(p.dirname(filePath), _splitOut);
    _write(created, 'class PainterDots {}\n');
    return ClassSplitResult(files: const {}, createdFiles: [created]);
  }
}

/// Writes as [FakeSourceWriter] does, a folder's Dart files formatted,
/// recording what it tidied, and throwing [folderFailure], when given,
/// on a folder, as `dart fix` can fail.
class _RecordingWriter extends FakeSourceWriter {
  _RecordingWriter({this.folderFailure}) : super(const FakeCodeFormatter());

  final Exception? folderFailure;

  /// The codes the last tidy of each path applied, by path.
  final Map<String, Set<String>> tidied = {};

  @override
  Future<void> tidy(
    Iterable<String> paths, {
    Set<String> codes = const {},
  }) async {
    for (final path in paths) {
      tidied[path] = codes;
    }
    final folders = paths.where(FileSystemEntity.isDirectorySync);
    if (folderFailure case final failure? when folders.isNotEmpty) {
      throw failure;
    }
    await formatter.formatFiles([
      for (final path in paths)
        if (FileSystemEntity.isDirectorySync(path))
          ...Directory(path)
              .listSync(recursive: true)
              .whereType<File>()
              .map((file) => file.path)
              .where((path) => path.endsWith('.dart'))
        else
          path,
    ]);
  }
}

void main() {
  late Directory root;
  late String project;
  late String mainPath;
  late String folder;
  late List<String> reloaded;

  /// The inliner removing through [maintenance], splitting through
  /// [splitter] and writing through [writer].
  PackageInliner inliner({
    _FakeMaintenance? maintenance,
    _FakeSplitter? splitter,
    _RecordingWriter? writer,
  }) => PackageInliner(
    writer ?? _RecordingWriter(),
    maintenance ?? _FakeMaintenance(),
    splitter ?? _FakeSplitter(),
    (paths) async => reloaded.addAll(paths),
  );

  /// A task the test disposes.
  BlockingTask task() {
    final task = BlockingTask(AppStrings.planning);
    addTearDown(task.dispose);
    return task;
  }

  setUp(() {
    root = Directory.systemTemp.createTempSync('fide_package_inliner_');
    project = p.join(root.path, 'app');
    mainPath = p.join(project, 'lib', 'main.dart');
    folder = p.join(project, 'lib', 'third_party', 'dots');
    reloaded = [];
    _write(
      p.join(project, 'pubspec.yaml'),
      'name: app\ndependencies:\n  dots: ^1.2.0\n',
    );
    _write(mainPath, _main);
    for (final MapEntry(key: path, value: content) in _dots.entries) {
      _write(p.join(root.path, 'dots', path), content);
    }
    _write(
      p.join(project, '.dart_tool', 'package_config.json'),
      jsonEncode({
        'configVersion': 2,
        'packages': [
          {'name': 'dots', 'rootUri': '../../dots'},
        ],
      }),
    );
  });

  tearDown(() => root.deleteSync(recursive: true));

  test(
    'copies the package into lib/third_party with its license, points '
    'the imports at it, removes it, then splits and heads the copy',
    () async {
      final maintenance = _FakeMaintenance();
      final splitter = _FakeSplitter();
      final writer = _RecordingWriter();
      final running = task();

      final outcome = await inliner(
        maintenance: maintenance,
        splitter: splitter,
        writer: writer,
      ).inline(project, 'dots', running);

      expect(outcome!.tone, StatusTone.success);
      expect(outcome.message, startsWith('Inlined dots: '));
      expect(
        outcome.message,
        endsWith(
          'in ${p.join('lib', 'third_party', 'dots')}, 1 file split to one '
          'class each, and removed it from pubspec.yaml',
        ),
      );
      expect(maintenance.removed, [
        ['dots'],
      ]);
      expect(
        File(mainPath).readAsStringSync(),
        startsWith("import 'package:app/third_party/dots/dots.dart';"),
      );
      expect(reloaded, [mainPath]);
      expect(
        File(p.join(folder, 'LICENSE')).readAsStringSync(),
        contains('MIT License'),
      );
      final header = File(p.join(folder, 'dots.dart')).readAsLinesSync().first;
      expect(header, startsWith('// Inlined from dots 1.2.0'));
      expect(
        File(p.join(folder, _splitOut)).readAsStringSync(),
        allOf(startsWith(header), endsWith('class PainterDots {}\n')),
      );
      expect(splitter.asked, containsAll(['dots.dart', 'options.dart']));
      // The copy fitted to every lint fix, the app's files to their imports'
      expect(writer.tidied[folder], isEmpty);
      expect(writer.tidied[mainPath], {'directives_ordering'});
      expect(running.step.value, "Fitting the copy to the project's lints…");
    },
  );

  for (final failure in [
    const ProcessException('dart', ['fix'], 'dart fix crashed'),
    const FileSystemException('dart fix could not write'),
  ]) {
    test('leaves the files it can not split nor tidy as written, the tidy '
        'failing with a ${failure.runtimeType}', () async {
      final splitter = _FakeSplitter({
        'dots.dart': StateError('would not compile'),
        'options.dart': const FileSystemException('moved'),
      });

      final outcome = await inliner(
        splitter: splitter,
        writer: _RecordingWriter(folderFailure: failure),
      ).inline(project, 'dots', task());

      expect(outcome!.succeeded, isTrue);
      expect(outcome.message, isNot(contains('split to one class')));
      expect(File(p.join(folder, _splitOut)).existsSync(), isFalse);
      expect(
        File(p.join(folder, 'src', 'options.dart')).readAsStringSync(),
        contains('class DotOptions {}'),
      );
    });
  }

  test('puts the files back and drops the copy when pub fails', () async {
    await expectLater(
      inliner(maintenance: _FakeMaintenance(fails: true))
          .inline(project, 'dots', task()),
      throwsA(isA<MaintenanceException>()),
    );

    expect(File(mainPath).readAsStringSync(), _main);
    expect(
      Directory(p.join(project, 'lib', 'third_party')).existsSync(),
      isFalse,
    );
  });

  test('writes nothing once its task is cancelled', () async {
    final maintenance = _FakeMaintenance();

    final outcome = await inliner(maintenance: maintenance)
        .inline(project, 'dots', task()..cancel());

    expect(outcome, isNull);
    expect(File(mainPath).readAsStringSync(), _main);
    expect(Directory(folder).existsSync(), isFalse);
    expect(maintenance.removed, isEmpty);
  });

  test('refuses a package pub has not resolved', () async {
    await expectLater(
      inliner().inline(project, 'missing', task()),
      throwsA(
        isA<PackageInlineException>().having(
          (error) => error.message,
          'message',
          'missing is not resolved: run pub get.',
        ),
      ),
    );
  });
}
