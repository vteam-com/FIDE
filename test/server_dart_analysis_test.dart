import 'dart:io';

import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/dart_analysis.dart';
import 'package:fide/models/dart_analysis.printed_context.dart';
import 'package:fide/models/dart_analysis.printed_diagnostic.dart';
import 'package:fide/models/document_state.dart';
import 'package:fide/models/open_documents.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/providers/build_service_providers.dart';
import 'package:fide/providers/dart_language_server_provider.dart';
import 'package:fide/providers/open_documents_notifier.dart';
import 'package:fide/providers/project_overview_providers.dart';
import 'package:fide/providers/settable.dart';
import 'package:fide/services/dart_analyzer.dart';
import 'package:fide/services/dart_fixer.dart';
import 'package:fide/services/project_diagnostics_source.dart';
import 'package:fide/services/project_diagnostics_source.diagnostics_checkpoint.dart';
import 'package:fide/services/server_dart_analysis.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'fake_file_content_reader.dart';
import 'notifier_container.dart';
import 'open_project_helper.dart';

/// The project the tests analyze.
const String _project = '/demo';

/// What `dart analyze` printed for an unused import and a duplicate
/// definition in a project named `demo`, as it prints them.
const String _printed =
    'Analyzing demo...\n'
    '\n'
    '  error - lib/p.dart:5:5 - The name \'dup\' is already defined. Try '
    'renaming one of the declarations. - duplicate_definition\n'
    '           - The first definition of this name at lib/d.dart:3:5.\n'
    "warning - lib/a.dart:1:8 - Unused import: 'dart:io'. Try removing the "
    'import directive. - unused_import\n'
    '   info - lib/a.dart:3:1 - Missing type annotation. Try adding a type '
    'annotation. - always_specify_types\n'
    '\n'
    '3 issues found.';

/// The diagnostics of [_printed], in another order.
final List<PrintedDiagnostic> _diagnostics = [
  const PrintedDiagnostic(
    tone: StatusTone.info,
    location: SourceLocation('$_project/lib/a.dart', 3),
    message: 'Missing type annotation. Try adding a type annotation.',
    code: 'always_specify_types',
  ),
  const PrintedDiagnostic(
    tone: StatusTone.warning,
    location: SourceLocation('$_project/lib/a.dart', 1, column: 8),
    message: "Unused import: 'dart:io'. Try removing the import directive.",
    code: 'unused_import',
  ),
  const PrintedDiagnostic(
    tone: StatusTone.error,
    location: SourceLocation('$_project/lib/p.dart', 5, column: 5),
    message:
        "The name 'dup' is already defined. Try renaming one of the "
        'declarations.',
    code: 'duplicate_definition',
    contexts: [
      PrintedContext(
        location: SourceLocation('$_project/lib/d.dart', 3, column: 5),
        message: 'The first definition of this name.',
      ),
    ],
  ),
];

/// A source of diagnostics the test sets up.
class _FakeSource implements ProjectDiagnosticsSource {
  @override
  bool hasAnalyzed = true;

  @override
  Set<String> shownFiles = {};

  @override
  int lateWrites = 0;

  /// What [settledDiagnostics] returns.
  List<PrintedDiagnostic>? diagnostics = _diagnostics;

  /// Runs as [settledDiagnostics] settles, such as an edit coming.
  void Function()? whileSettling;

  /// How many times [settledDiagnostics] was asked.
  int settles = 0;

  @override
  Future<List<PrintedDiagnostic>?> settledDiagnostics({
    Future<void>? stop,
  }) async {
    settles++;
    whileSettling?.call();
    return diagnostics;
  }
}

/// A `dart analyze` counting its runs, finding nothing.
class _CountingAnalyzer implements DartAnalyzer {
  /// How many times it ran.
  int runs = 0;

  @override
  Future<DartAnalysis> analyze(String projectPath, {Future<void>? stop}) async {
    runs++;
    return DartAnalysis.parse(
      'Analyzing demo...\nNo issues found!',
      rootPath: projectPath,
    );
  }
}

/// A `dart fix` whose dry runs, counted, propose fixes for [proposed].
class _CountingFixer implements DartFixer {
  /// The codes each dry run proposes fixes for.
  Set<String> proposed = {'unused_import'};

  /// How many dry runs ran.
  int dryRuns = 0;

  @override
  Future<List<String>> apply(String projectPath, Set<String> codes) =>
      throw UnimplementedError();

  @override
  Future<Set<String>?> fixableCodes(
    String projectPath, {
    Future<void>? stop,
  }) async {
    dryRuns++;
    return proposed;
  }
}

void main() {
  group('DartAnalysis.printed', () {
    test('prints as dart analyze does, sorted as it sorts', () {
      final analysis = DartAnalysis.printed(_diagnostics, rootPath: _project);
      final parsed = DartAnalysis.parse(_printed, rootPath: _project);

      expect(analysis.output, _printed);
      expect(analysis.deduction, parsed.deduction);
      expect(
        [for (final issue in analysis.issues) issue.label],
        [for (final issue in parsed.issues) issue.label],
      );
    });

    test('prints a single issue, and none, as dart analyze does', () {
      expect(
        DartAnalysis.printed([_diagnostics.first], rootPath: _project).output,
        endsWith('\n\n1 issue found.'),
      );
      expect(
        DartAnalysis.printed(const [], rootPath: _project).output,
        'Analyzing demo...\nNo issues found!',
      );
    });
  });

  group('DiagnosticsCheckpoint', () {
    test('holds while no file was written the source could not read', () {
      final source = _FakeSource()..lateWrites = 2;
      final checkpoint = DiagnosticsCheckpoint.of(source);

      expect(checkpoint.isCurrentFor(source), isTrue);
      source.lateWrites++;
      expect(checkpoint.isCurrentFor(source), isFalse);
    });

    test('a source started since holds while it counts no such write', () {
      final started = _FakeSource();

      expect(DiagnosticsCheckpoint.of(null).isCurrentFor(started), isTrue);
      started.lateWrites++;
      expect(DiagnosticsCheckpoint.of(null).isCurrentFor(started), isFalse);
    });
  });

  group('ServerDartAnalysis', () {
    late _FakeSource source;
    late OpenDocuments documents;
    late Directory folder;
    late String shown;

    /// Reads the analysis from [source] with the editor's [documents].
    Future<DartAnalysis?> read() =>
        ServerDartAnalysis(() => documents).read(_project, source);

    setUp(() {
      source = _FakeSource();
      documents = OpenDocuments.empty;
      folder = Directory.systemTemp.createTempSync('fide_server_analysis_');
      addTearDown(() => folder.deleteSync(recursive: true));
      shown = p.join(folder.path, 'main.dart');
      File(shown).writeAsStringSync('int saved = 1;\n');
    });

    /// The editor showing [shown] with [content], [isDirty] or not.
    OpenDocuments showing(String content, {bool isDirty = false}) =>
        OpenDocuments(
          documents: [
            DocumentState(filePath: shown, content: content, isDirty: isDirty),
          ],
          activeIndex: 0,
        );

    test("prints the source's diagnostics once settled", () async {
      expect((await read())?.output, _printed);
      expect(source.settles, 1);
    });

    test('reads a shown file saved, as on disk', () async {
      source.shownFiles = {shown};
      documents = showing('int saved = 1;\n');

      expect((await read())?.output, _printed);
    });

    test('refuses before the first analysis ends', () async {
      source.hasAnalyzed = false;

      expect(await read(), isNull);
      expect(source.settles, 0);
    });

    test('refuses a shown file with unsaved edits', () async {
      source.shownFiles = {shown};
      documents = showing('int typed = 1;\n', isDirty: true);

      expect(await read(), isNull);
      expect(source.settles, 0);
    });

    test('refuses a shown file differing from the file on disk', () async {
      source.shownFiles = {shown};
      documents = showing('int loaded = 1;\n');

      expect(await read(), isNull);
    });

    test('refuses a shown file the editor has not open', () async {
      source.shownFiles = {shown};

      expect(await read(), isNull);
    });

    test('refuses when an edit comes while it settles', () async {
      source.whileSettling = () => documents = showing('int typed = 1;\n');

      expect(await read(), isNull);
    });

    test('refuses when a file it cannot read is written meanwhile', () async {
      source.whileSettling = () => source.lateWrites++;

      expect(await read(), isNull);
    });

    test('refuses what the source cannot print', () async {
      source.diagnostics = null;

      expect(await read(), isNull);
    });
  });

  group('dartAnalysisProvider', () {
    late ProviderContainer container;
    late _CountingAnalyzer analyzer;
    late _FakeSource source;
    late _CountingFixer fixer;

    /// Saves a file, then lets saves pause and the analysis run again.
    Future<DartAnalysis?> afterSave() async {
      container.read(savedFilesRevisionProvider.notifier).bump();
      await Future<void>.delayed(AppDuration.saveBurstPause * 2);
      return container.read(dartAnalysisProvider.future);
    }

    setUp(() async {
      analyzer = _CountingAnalyzer();
      source = _FakeSource();
      fixer = _CountingFixer();
      container = ProviderContainer(
        overrides: [
          dartAnalyzerProvider.overrideWithValue(analyzer),
          dartFixerProvider.overrideWithValue(fixer),
          projectDiagnosticsSourceProvider.overrideWithValue(source),
        ],
      );
      addTearDown(container.dispose);
      openProjectAt(container, _project);
      container.listen(dartAnalysisProvider, (_, _) {});
      await container.read(dartAnalysisProvider.future);
    });

    test(
      'runs dart analyze first, then reads the server after a save',
      () async {
        expect(analyzer.runs, 1);

        expect((await afterSave())?.output, _printed);
        expect(analyzer.runs, 1);
        expect(source.settles, 1);
      },
    );

    test('runs dart analyze after a write the server cannot read', () async {
      source.lateWrites++;

      await afterSave();
      expect(analyzer.runs, 2);
      expect(source.settles, 0);

      // Caught up by that run: the server stands in again
      expect((await afterSave())?.output, _printed);
      expect(analyzer.runs, 2);
    });

    test('tells what dart fix fixes, a dry run once per new code', () async {
      // Nothing found: no dry run
      expect(fixer.dryRuns, 0);

      final first = await afterSave();
      expect(fixer.dryRuns, 1);
      expect(first?.fixableCodes, {'unused_import'});

      // The same codes again: known, no other dry run
      final second = await afterSave();
      expect(fixer.dryRuns, 1);
      expect(second?.fixableCodes, {'unused_import'});
    });

    test('runs dart analyze once the quality is refreshed', () async {
      refreshProjectQuality(container.invalidate);
      await container.read(dartAnalysisProvider.future);

      expect(analyzer.runs, 2);
      expect(source.settles, 0);
    });

    test('runs dart analyze when the server refuses', () async {
      source.diagnostics = null;

      await afterSave();
      expect(analyzer.runs, 2);
      expect(source.settles, 1);
    });

    test('runs dart analyze without a server', () async {
      container.updateOverrides([
        dartAnalyzerProvider.overrideWithValue(analyzer),
        dartFixerProvider.overrideWithValue(fixer),
        projectDiagnosticsSourceProvider.overrideWithValue(null),
      ]);

      await afterSave();
      expect(analyzer.runs, 2);
    });
  });

  test('a save tells which files it wrote', () async {
    const path = '$_project/lib/a.dart';
    final (documents, container) = openDocumentsOf(
      reader: FakeFileContentReader()..files[path] = 'int a = 1;\n',
    );
    addTearDown(container.dispose);
    await documents.open(path);

    await documents.save(path, 'int a = 2;\n');

    expect(container.read(lastSavedFilesProvider), [path]);
  });
}
