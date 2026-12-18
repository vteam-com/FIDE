import 'package:fide/models/dart_analysis.dart';
import 'package:fide/models/dart_fix_codes.dart';
import 'package:fide/models/open_documents.dart';
import 'package:fide/providers/build_service_providers.dart';
import 'package:fide/providers/dart_language_server_provider.dart';
import 'package:fide/providers/open_documents_notifier.dart';
import 'package:fide/providers/project_analysis_provider.dart';
import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:fide/providers/settable.dart';
import 'package:fide/services/project_diagnostics_source.diagnostics_checkpoint.dart';
import 'package:fide/services/server_dart_analysis.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What the last `dart analyze` run of the open project to end had seen
/// of the Dart language server; null until one ends, and again once the
/// project's quality is refreshed, so the next run is `dart analyze`'s.
final dartAnalyzeCheckpointProvider = settableProvider<DiagnosticsCheckpoint?>((
  ref,
) {
  ref.watch(currentProjectPathProvider);
  return null;
});

/// Which diagnostic codes of the open project `dart fix` fixes, as far as
/// its dry runs have looked; nothing known again on a project switch.
final dartFixCodesProvider = settableProvider<DartFixCodes>((ref) {
  ref.watch(currentProjectPathProvider);
  return const DartFixCodes();
});

/// The run of the `dart analyze` analysis of the project at
/// [projectPath], building with [ref]: once `dart analyze` has run, the
/// Dart language server's diagnostics stand in for it while the server
/// runs, its first analysis done, and sees every file as saved (see
/// [ServerDartAnalysis]), saving a whole analysis of the project after
/// each save; `dart analyze` runs otherwise, and after a file the server
/// can't read again at once was written (pubspec.yaml,
/// analysis_options.yaml). A newer save or refresh stops either.
///
/// Either way, the analysis tells which of its codes `dart fix` fixes
/// ([DartAnalysis.fixableCodes]), from a dry run only when it lists a code
/// none has looked at in the project ([dartFixCodesProvider]).
///
/// The server is never started for it: without an editor shown, there is
/// none.
ProjectAnalysisRun<DartAnalysis> dartAnalysisRun(Ref ref, String projectPath) {
  final analyzer = ref.watch(dartAnalyzerProvider);
  final fixer = ref.watch(dartFixerProvider);
  final stop = runSuperseded(ref);
  final server = ref.read(projectDiagnosticsSourceProvider);
  final checkpoint = ref.read(dartAnalyzeCheckpointProvider);
  final fromServer = ServerDartAnalysis(
    () => ref.mounted ? ref.read(openDocumentsProvider) : OpenDocuments.empty,
  );
  Future<DartAnalysis> withFixableCodes(DartAnalysis analysis) async {
    final codes = analysis.codes;
    var known = ref.read(dartFixCodesProvider);
    if (known.uncheckedAmong(codes).isNotEmpty) {
      final proposed = await fixer.fixableCodes(projectPath, stop: stop);
      // Failed or stopped: no fix offered, the codes checked next time
      if (proposed == null || !ref.mounted) return analysis;
      known = known.afterDryRun(codes, proposed);
      ref.read(dartFixCodesProvider.notifier).set(known);
    }
    return analysis.withFixableCodes(known.fixableAmong(codes));
  }

  return () async {
    if (server != null && (checkpoint?.isCurrentFor(server) ?? false)) {
      final analysis = await fromServer.read(projectPath, server, stop: stop);
      if (analysis != null) return withFixableCodes(analysis);
    }
    final started = DiagnosticsCheckpoint.of(server);
    final analysis = await analyzer.analyze(projectPath, stop: stop);
    if (ref.mounted) {
      ref.read(dartAnalyzeCheckpointProvider.notifier).set(started);
    }
    return withFixableCodes(analysis);
  };
}
