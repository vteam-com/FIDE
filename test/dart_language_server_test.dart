
import 'package:fide/panels/center/editor/editor_diagnostics.dart';
import 'package:fide/panels/center/editor/editor_session.dart';
import 'package:fide/services/dart_language_server.dart';
import 'package:fide/services/git_diffs.dart';
import 'package:fide/services/git_runner.dart';
import 'package:fide/services/process_runner.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'fake_code_formatter.dart';
import 'fake_file_content_reader.dart';
import 'language_server_test_support.dart';
import 'notifier_container.dart';

/// The real `dart language-server`, driven through the editor's session.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late String project;
  late DartLanguageServer server;
  late String mainPath;
  late String otherPath;

  setUpAll(() async {
    (project, server) = await startLanguageServerOn('fide_lsp_', {
      'pubspec.yaml': 'name: probe\nenvironment:\n  sdk: ^3.0.0\n',
      'lib/main.dart': 'int count = 1;\n',
      'lib/other.dart': 'String other = 1;\n',
    });
    mainPath = p.join(project, 'lib', 'main.dart');
    otherPath = p.join(project, 'lib', 'other.dart');
  });

  test('checks and completes the text as typed, and only that file', () async {
    final (documents, _) = openDocumentsOf(
      reader: FakeFileContentReader()..files[mainPath] = 'int count = 1;\n',
    );
    await documents.open(mainPath);
    final session = EditorSession(
      documents: documents,
      formatter: const FakeCodeFormatter(),
      git: GitDiffs(const GitRunner(ProcessRunner())),
      languageServer: server,
    )..load(documents.state.active!);
    expect(server.shownFiles, {mainPath});
    final diagnostics = EditorDiagnostics(
      session.code,
      server: server.diagnostics,
    )..show(mainPath, null);
    addTearDown(() {
      diagnostics.dispose();
      session.dispose();
    });

    // Unsaved: the file on disk has no error
    session.code.text =
        "int count = 'unsaved';\nint typedOnly = 2;\nint use() => typedOnly;\n";

    await pollUntil(
      () =>
          server.diagnostics.of(otherPath).isNotEmpty &&
          session.code.diagnostics.isNotEmpty,
    );
    expect(
      session.code.diagnostics.single.message,
      contains("'String' can't be assigned to a variable of type 'int'"),
    );
    expect(session.code.diagnostics.single.range['start'], {
      'line': 0,
      'character': 12,
    });

    final completions = await server.config.getCompletions(
      mainPath,
      2,
      'int use() => '.length,
    );
    expect(completions.map((c) => c.label), contains('typedOnly'));
  }, timeout: languageServerTestTimeout);
}
