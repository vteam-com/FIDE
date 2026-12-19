import 'package:fide/constants/data_keys.dart';
import 'package:fide/models/pub_cache_gc_report.dart';
import 'package:fide/services/disk_usage_reader.dart';
import 'package:fide/services/flutter_sdk.dart';
import 'package:fide/services/process_runner.dart';

/// Prunes the pub cache every project shares through
/// `dart pub cache gc`, which deletes the package versions none of the
/// projects pub knows of uses.
class PubCacheService {
  /// Creates the service running [_dart]'s pub through [_runner],
  /// measuring what it would delete with [_reader].
  const PubCacheService(this._runner, this._dart, this._reader);

  /// Lists what `gc` would delete, deleting nothing.
  static const String _dryRunFlag = '--dry-run';

  /// Deletes without asking, as nobody answers the question on stdin.
  static const String _forceFlag = '--force';

  /// The arguments of `dart pub cache gc`, without its flags.
  static const List<String> _gcArguments = [
    DataKeys.pub,
    DataKeys.cache,
    DataKeys.gc,
  ];

  final ProcessRunner _runner;
  final DartCommand _dart;
  final DiskUsageReader _reader;

  /// What `dart pub cache gc` would delete and how much disk it takes;
  /// null when the command fails or can't run.
  Future<PubCacheGcReport?> unused() async {
    final output = await _runner.outputOf(await _dart(), [
      ..._gcArguments,
      _dryRunFlag,
    ]);
    if (output == null) return null;
    final paths = PubCacheGcReport.pathsIn(output);
    return PubCacheGcReport(
      paths: paths,
      bytes: await _reader.totalOf(paths),
      activeProjects: PubCacheGcReport.projectsIn(output),
    );
  }

  /// Deletes the package versions none of the projects pub knows of
  /// uses; throws an [Exception] with pub's error when it fails.
  Future<void> removeUnused() async {
    await _runner.runChecked(await _dart(), [..._gcArguments, _forceFlag]);
  }
}
