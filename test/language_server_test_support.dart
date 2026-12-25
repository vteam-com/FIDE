import 'package:fide/services/dart_language_server.dart';
import 'package:fide/services/flutter_sdk.dart';
import 'package:fide/services/login_shell_environment.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_files.dart';

/// Longest the real server may take to analyze a small test project.
const Duration _analysisTimeout = Duration(seconds: 60);

/// Longest a test on the real server may run: the analysis wait, then
/// what it checks.
const Timeout languageServerTestTimeout = Timeout(Duration(minutes: 2));

/// How often [pollUntil] checks its condition.
const Duration _pollInterval = Duration(milliseconds: 50);

/// Waits until [condition] holds, failing after the time the real server
/// may take to analyze a small project.
Future<void> pollUntil(bool Function() condition) async {
  final deadline = DateTime.now().add(_analysisTimeout);
  while (!condition()) {
    if (DateTime.now().isAfter(deadline)) fail('Timed out waiting');
    await Future<void>.delayed(_pollInterval);
  }
}

/// The real `dart language-server` on a new temporary project ([tempDir]
/// named after [prefix]) holding [files] (by path from its folder), and
/// that project's path: called in `setUpAll`, the server stops and the
/// project goes when the group ends.
Future<(String, DartLanguageServer)> startLanguageServerOn(
  String prefix,
  Map<String, String> files,
) async {
  final project = tempDir(prefix).path;
  writeFiles(project, files);
  final server = await DartLanguageServer.start(
    dart: FlutterSdk.dartExecutable,
    projectPath: project,
    environment: LoginShellEnvironment().load,
  );
  addTearDown(server.dispose);
  return (project, server);
}
