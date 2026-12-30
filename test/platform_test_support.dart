import 'dart:io';

import 'package:fide/models/command_runs.dart';
import 'package:fide/models/flutter_metadata.dart';
import 'package:fide/providers/command_runner.dart';
import 'package:fide/services/app_identifier_reader.dart';
import 'package:fide/services/flutter_create.dart';
import 'package:fide/services/git_runner.dart';
import 'package:fide/services/platform_editor.dart';
import 'package:fide/services/process_runner.dart';
import 'package:fide/services/project_maintenance_service.dart';
import 'package:path/path.dart' as p;

import 'disk_services.dart';
import 'fake_process_runner.dart';
import 'test_files.dart';

/// The `.metadata` of an app on [platforms].
String appMetadata(Iterable<String> platforms) => [
  'project_type: app',
  'migration:',
  '  platforms:',
  for (final platform in platforms) ...[
    '    - platform: $platform',
    '      create_revision: aaa',
  ],
  '',
].join('\n');

/// Writes what `flutter create` does of an app on the platforms of
/// [command], when it is one, leaving out those in [off], as Flutter does
/// the platforms turned off.
void createAsFlutter(List<String> command, {Set<String> off = const {}}) {
  if (command case ['flutter', 'create', ..., final app]) {
    final platforms = command[command.indexOf('--platforms') + 1].split(',');
    writeFiles(app, {
      FlutterMetadata.fileName: appMetadata(platforms),
      'test/widget_test.dart': '// The counter app\n',
      for (final platform in platforms)
        if (!off.contains(platform)) '$platform/created.txt': platform,
    });
  }
}

/// A runner scaffolding what `flutter create` makes ([createAsFlutter]),
/// every other command succeeding.
ScriptedProcessRunner flutterRunner({Set<String> off = const {}}) =>
    ScriptedProcessRunner(
      onRun: (command) => createAsFlutter(command, off: off),
    );

/// The git of a repository holding a copy of every file but [untracked],
/// by path from the folder asked about; of no repository when null.
ScriptedProcessRunner gitRunner(List<String>? untracked) => untracked == null
    ? ScriptedProcessRunner(exitCode: 128)
    : ScriptedProcessRunner(
        results: {
          'git ls-files --others -z': processResult(
            stdout: untracked.join(GitRunner.nul),
          ),
        },
      );

/// The editor of platforms on disk running Flutter through [runner], and
/// git through [git], the real one unless given.
PlatformEditor diskPlatformEditor(
  ProcessRunner runner, {
  ProcessRunner git = const ProcessRunner(),
}) => PlatformEditor(
  FlutterCreate(runner),
  GitRunner(git),
  identifiers: const AppIdentifierReader(diskConfig),
  config: diskConfig,
  entries: diskEntries,
  maintenance: ProjectMaintenanceService(runner, config: diskConfig),
);

/// The commands running, as [runs] tells them.
class ToldCommandRunner extends CommandRunner {
  /// Creates the runner telling [runs].
  ToldCommandRunner(this.runs);

  /// The runs told.
  final CommandRuns runs;

  @override
  CommandRuns build() => runs;
}

/// The names of what is in the folder at [path], sorted.
List<String> entriesOf(String path) =>
    [for (final entry in Directory(path).listSync()) p.basename(entry.path)]
      ..sort();
