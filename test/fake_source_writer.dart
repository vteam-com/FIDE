import 'package:fide/services/code_formatter.dart';
import 'package:fide/services/compile_checker.dart';
import 'package:fide/services/process_runner.dart';
import 'package:fide/services/source_writer.dart';

/// A [SourceWriter] for files no analysis resolves: it formats and
/// writes them as the real one does, but checks nothing compiles and
/// runs no `dart fix`.
class FakeSourceWriter extends SourceWriter {
  /// Creates the writer formatting through [formatter].
  FakeSourceWriter([this.formatter = const CodeFormatter(ProcessRunner())])
    : super(
        const _AnyCompiles(),
        formatter,
        const ProcessRunner(),
        () async => _noDart,
      );

  /// The Dart tool never run.
  static const String _noDart = 'dart';

  /// Formats the files written.
  final CodeFormatter formatter;

  @override
  Future<void> tidy(Iterable<String> paths, {Set<String> codes = const {}}) =>
      formatter.formatFiles(paths);
}

/// A [CompileChecker] taking every change as compiling.
class _AnyCompiles implements CompileChecker {
  const _AnyCompiles();

  @override
  Future<void> checkCompiles(
    Map<String, String> contents,
    String action,
  ) async {}
}
