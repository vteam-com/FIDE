import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:analyzer/dart/analysis/analysis_context.dart';
import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/nullability_suffix.dart';
import 'package:analyzer/source/source_range.dart';
import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/code_taxonomy.dart';
import 'package:fide/models/dart_package_config.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/models/lookup_field.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/readable_error.dart';
import 'package:fide/models/search_result.dart';
import 'package:fide/models/text_edit.dart';
import 'package:fide/models/unique_name.dart';
import 'package:fide/services/code_navigator.dart';
import 'package:fide/services/compile_checker.dart';
import 'package:fide/services/compile_errors.dart';
import 'package:fide/services/file_type_utils.dart';
import 'package:fide/services/flutter_sdk.dart';
import 'package:fide/services/lookup_field_resolver.dart';
import 'package:fide/services/name_locator.dart';
import 'package:fide/services/name_uses.dart';
import 'package:fide/services/resolved_code_runner.dart';
import 'package:fide/services/resolved_units.dart';
import 'package:fide/services/superseding_jobs.dart';
import 'package:fide/services/symbol_renamer.dart';
import 'package:fide/services/widget_states.dart';
import 'package:logging/logging.dart';
import 'package:path/path.dart' as p;

part 'reference_finder.callee_visitor.dart';
part 'reference_finder.callees_request.dart';
part 'reference_finder.check_compiles_request.dart';
part 'reference_finder.declaration_request.dart';
part 'reference_finder.definition_request.dart';
part 'reference_finder.file_texts.dart';
part 'reference_finder.find_references_request.dart';
part 'reference_finder.lookup_field_request.dart';
part 'reference_finder.lookup_fields.dart';
part 'reference_finder.lookup_fields_request.dart';
part 'reference_finder.reference_request.dart';
part 'reference_finder.reference_worker.dart';
part 'reference_finder.rename_at_caret_request.dart';
part 'reference_finder.rename_request.dart';
part 'reference_finder.resolved_analysis_request.dart';

/// Finds where a project uses a declaration (its consumers), by resolving
/// the code with the Dart analyzer rather than matching text, so `build`
/// finds calls of that `build` only.
///
/// The analysis lives in a background isolate started on first use and kept
/// for later lookups, which then only re-read files changed on disk; it
/// answers every narrow interface this class implements, so its clients
/// depend on the one they use and share the one analysis, the
/// project-wide analyses resolving the code too ([ResolvedCodeRunner]).
/// It answers one request at a time, so the unsaved edits or planned
/// changes a lookup or a compile check overlays are gone before a
/// project-wide analysis runs; a change to the project's pubspec,
/// analysis options or package config builds the analysis again.
class ReferenceFinder
    implements
        CodeNavigator,
        SymbolRenamer,
        LookupFieldResolver,
        CompileChecker,
        ResolvedCodeRunner {
  /// The error message of a [find] or [callees] a newer one replaced
  /// before it started.
  static const String superseded = EditorStrings.aNewerLookupReplacedThis;

  /// Creates a finder for the project at `projectPath`, resolving against
  /// the Dart SDK `dartSdkPath` finds, such as the session's
  /// `dartSdkPathProvider`.
  ReferenceFinder({required this._projectPath, required this._dartSdkPath});

  /// Root of the Dart SDK bundled with Flutter.
  final DartSdkFinder _dartSdkPath;

  Isolate? _isolate;

  final String _projectPath;

  Future<SendPort>? _worker;

  /// Stops the background analysis.
  void dispose() => _isolate?.kill(priority: Isolate.immediate);

  @override
  Future<List<SearchResult>> find({
    required String filePath,
    required int line,
    required int column,
  }) => _request(FindReferencesRequest(filePath, line, column));

  @override
  Future<List<SearchResult>> callees({
    required String filePath,
    required int line,
    required int column,
  }) => _request(CalleesRequest(filePath, line, column));

  @override
  Future<SearchResult> definition({
    required String filePath,
    required int offset,
    required String content,
  }) => _request(DefinitionRequest(filePath, offset, content));

  @override
  Future<LookupField> lookupField({
    required String filePath,
    required int offset,
  }) => _request(LookupFieldRequest(filePath, offset));

  @override
  Future<List<LookupSiteField>> lookupFields(List<LookupSite> sites) =>
      _request(LookupFieldsRequest(sites));

  @override
  Future<void> checkCompiles(Map<String, String> contents, String action) =>
      _request(CheckCompilesRequest(contents, action));

  @override
  Future<T> runResolved<T>(ResolvedAnalysis<T> analysis) =>
      _request(ResolvedAnalysisRequest(analysis));

  @override
  Future<Map<String, String>> rename({
    required String filePath,
    required int line,
    required int column,
    required String newName,
  }) => _request(RenameRequest(filePath, line, column, newName));

  @override
  Future<Map<String, String>> renameAtCaret({
    required String filePath,
    required int offset,
    required String newName,
  }) => _request(RenameAtCaretRequest(filePath, offset, newName));

  /// Sends [request] to the worker and returns its answer, throwing the
  /// error message it answers with instead.
  Future<T> _request<T>(ReferenceRequest<T> request) async {
    final worker = await (_worker ??= _spawn());
    final reply = ReceivePort();
    // A worker ending before it answers, such as once disposed, answers
    // null, so whoever waits fails instead of waiting forever
    final isolate = _isolate;
    isolate?.addOnExitListener(reply.sendPort);
    worker.send((request, reply.sendPort));
    final replied = await reply.first as _ReferenceReply?;
    isolate?.removeOnExitListener(reply.sendPort);
    reply.close();
    if (replied == null) throw StateError(EditorStrings.analysisEnded);
    final (:answer, :error) = replied;
    if (error != null) throw Exception(error);
    return request.answerFrom(answer);
  }

  /// Starts the analysis isolate and returns its request port.
  Future<SendPort> _spawn() async {
    final String sdkPath;
    try {
      sdkPath = await _dartSdkPath();
    } catch (_) {
      _worker = null;
      rethrow;
    }
    // A worker failing to start reports its error, or just exits, on the
    // same port, so the lookups waiting on it fail instead of hanging
    final ready = ReceivePort();
    _isolate = await Isolate.spawn(
      _ReferenceWorker.main,
      (ready.sendPort, _projectPath, sdkPath),
      onError: ready.sendPort,
      onExit: ready.sendPort,
    );
    final started = await ready.first;
    ready.close();
    if (started is SendPort) return started;
    _worker = null;
    throw Exception(
      '${EditorStrings.cantAnalyze(_projectPath)}: '
      '${started is List ? started.first : 'the analysis stopped'}',
    );
  }
}
