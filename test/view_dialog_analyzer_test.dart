import 'dart:io';

import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/diagnostic/diagnostic.dart';
import 'package:analyzer/error/error.dart';
import 'package:fide/models/view_dialog_review.dart';
import 'package:fide/services/reference_finder.dart';
import 'package:fide/services/view_dialog_analyzer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'resolved_code_helper.dart';

/// The few Flutter classes the views below use, in a package of their
/// own as Flutter's are, so the test resolves without Flutter.
const String _framework = '''
import 'package:ui/foundation.dart';

abstract class BuildContext {}

abstract class Widget {
  const Widget({Object? key});
}

abstract class StatelessWidget extends Widget {
  const StatelessWidget({super.key});

  Widget build(BuildContext context);
}

abstract class StatefulWidget extends Widget {
  const StatefulWidget({super.key});

  State createState();
}

abstract class State<T extends StatefulWidget> {
  late T widget;
  late BuildContext context;
  bool mounted = true;

  void setState(void Function() change) => change();

  Widget build(BuildContext context);
}

class Scaffold extends Widget {
  const Scaffold();
}

class Text extends Widget {
  const Text(String text);
}

class AlertDialog extends Widget {
  const AlertDialog({Widget? title, Widget? content, VoidCallback? onClose});
}

class Navigator {
  static void pop(BuildContext context) {}
}

Future<T?> showDialog<T>({
  required BuildContext context,
  required Widget Function(BuildContext context) builder,
}) async => null;
''';

/// The typedef the framework's callbacks are declared with, in a library
/// of its own, as Flutter's `foundation`.
const String _foundation = '''
typedef VoidCallback = void Function();
''';

/// A screen opening dialogs: one reading a local, its widget's fields
/// and a method of its state; one with no value from the view; one
/// changing the view's state; one reading `mounted`; one building a
/// private widget of the view; one returned after other code; one in an
/// extension of its state, calling the extension's method.
const String _screen = '''
import 'package:ui/foundation.dart';
import 'package:ui/framework.dart';
import 'package:demo/labels.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.title, this.onDone});

  final String title;

  final VoidCallback? onDone;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  int _count = 0;

  Future<void> _confirm(String name) async {
    final label = '\$deleteLabel \$name';
    await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(label),
        content: Text(widget.title),
        onClose: () {
          _save();
          widget.onDone?.call();
          Navigator.pop(dialogContext);
        },
      ),
    );
  }

  void _about() {
    showDialog<void>(
      context: context,
      builder: (_) => const AlertDialog(title: Text(aboutLabel)),
    );
  }

  void _counting() {
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(onClose: () => _count++),
    );
  }

  void _checking() {
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(onClose: () => print(mounted)),
    );
  }

  void _picking() {
    showDialog<void>(context: context, builder: (_) => const _Picker());
  }

  void _computing() {
    showDialog<void>(
      context: context,
      builder: (_) {
        final text = '\$_count';
        return AlertDialog(title: Text(text));
      },
    );
  }

  void _save() {}

  @override
  Widget build(BuildContext context) => const Scaffold();
}

extension _Actions on _SettingsScreenState {
  void remove() {}

  void confirmRemove() {
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(onClose: remove),
    );
  }
}

class _Picker extends StatelessWidget {
  const _Picker();

  @override
  Widget build(BuildContext context) => const Text('pick');
}
''';

/// Labels the first two dialogs read.
const String _labels = '''
const String deleteLabel = 'Delete';
const String aboutLabel = 'About';
''';

/// The package configuration naming the project `demo`, and the
/// framework's package `ui`.
const String _packageConfig = '''
{
  "configVersion": 2,
  "packages": [
    {"name": "demo", "rootUri": "../", "packageUri": "lib/"},
    {"name": "ui", "rootUri": "../ui/", "packageUri": "lib/"}
  ]
}
''';

void main() {
  late String project;
  late ReferenceFinder runner;

  setUp(() {
    project = Directory.systemTemp
        .createTempSync('view_dialog_')
        .resolveSymbolicLinksSync();
    File(p.join(project, 'pubspec.yaml')).writeAsStringSync('name: demo\n');
    File(p.join(project, '.dart_tool', 'package_config.json'))
      ..createSync(recursive: true)
      ..writeAsStringSync(_packageConfig);
    for (final (path, content) in [
      ('ui/lib/framework.dart', _framework),
      ('ui/lib/foundation.dart', _foundation),
      ('lib/labels.dart', _labels),
      ('lib/screens/settings_screen.dart', _screen),
    ]) {
      File(p.join(project, path))
        ..createSync(recursive: true)
        ..writeAsStringSync(content);
    }
    runner = resolvedCodeOf(project);
  });

  tearDown(() => Directory(project).deleteSync(recursive: true));

  Future<ViewDialogReview> review() =>
      const ViewDialogAnalyzer().review(project, runner);

  test('a later review drops a view deleted since, and finds it once '
      'written again', () async {
    final screen = File(p.join(project, 'lib/screens/settings_screen.dart'));
    expect((await review()).dialogs, hasLength(greaterThan(0)));

    screen.deleteSync();
    final deleted = await review();
    expect(deleted.viewCount, 0);
    expect(deleted.dialogs, isEmpty);

    screen.writeAsStringSync(_screen);
    expect((await review()).dialogs, hasLength(greaterThan(0)));
  });

  test('lists the dialogs views build, each with its fix or why not', () async {
    final found = await review();

    expect(found.viewCount, 1);
    expect(found.dialogs.map((dialog) => dialog.summary).toSet(), {
      'showDialog builds AlertDialog in SettingsScreen',
      'showDialog builds _Picker in SettingsScreen',
    });
    expect(
      [for (final dialog in found.dialogs) dialog.noFix],
      [
        null,
        null,
        'No automatic fix: it changes the view\'s state.',
        'No automatic fix: it reads the view\'s mounted.',
        'No automatic fix: it uses _Picker, private to the view.',
        'No automatic fix: its builder runs code before returning the dialog.',
        null,
      ],
    );
    expect(found.dialogs.first.fix!.nameHint, 'SettingsDialog');
    expect(found.takenNames, containsAll(['SettingsScreen', 'AlertDialog']));
  });

  test(
    'Extract Dialog moves the dialog with what it reads, compiling',
    () async {
      final found = await review();
      final fix = found.dialogs.first.fix!.named('DeleteDialog');

      expect(fix.label, 'Extract Dialog');
      expect(fix.done, 'Extracted DeleteDialog');
      expect(
        fix.edits.first.replacement,
        'DeleteDialog(label: label, title: widget.title, save: _save, '
        'onDone: widget.onDone)',
      );
      final created = fix.created['lib/dialogs/delete_dialog.dart']!;
      expect(created, contains("import 'package:ui/framework.dart';"));
      expect(created, contains('final String label;'));
      expect(created, contains('final void Function() save;'));
      // A typedef's type is written out, its library left unimported
      expect(created, contains('final void Function()? onDone;'));
      expect(created, isNot(contains('foundation.dart')));
      expect(created, contains('Navigator.pop(context)'));
      expect(created, contains('save();'));
      expect(created, contains('Text(title)'));

      // The view keeps its import of the labels, which _about still reads
      const screen = 'lib/screens/settings_screen.dart';
      final applied = fix.applyTo({
        screen: File(p.join(project, screen)).readAsStringSync(),
      });
      final edited = applied.contents[screen]!;
      expect(
        edited,
        contains("import 'package:demo/dialogs/delete_dialog.dart';"),
      );
      expect(edited, contains("import 'package:demo/labels.dart';"));
      for (final MapEntry(key: path, value: content)
          in applied.contents.entries) {
        File(p.join(project, path))
          ..createSync(recursive: true)
          ..writeAsStringSync(content);
      }
      expect(await _errorsIn(project, testDartSdkPath), isEmpty);
    },
  );

  test('Extract Dialog passes the methods of the view\'s extension', () async {
    final found = await review();
    final fix = found.dialogs.last.fix!.named('RemoveDialog');

    expect(found.dialogs.last.owner, 'SettingsScreen');
    expect(fix.edits.first.replacement, 'RemoveDialog(remove: remove)');
    expect(
      fix.created['lib/dialogs/remove_dialog.dart'],
      contains('AlertDialog(onClose: remove)'),
    );
  });

  test('Extract Dialog takes nothing from a view reading nothing', () async {
    final found = await review();
    final fix = found.dialogs[1].fix!.named('AboutDialog');

    expect(fix.edits.first.replacement, 'const AboutDialog()');
    // _confirm still reads the labels, so only the call changes
    expect(fix.edits, hasLength(1));
    expect(
      fix.created['lib/dialogs/about_dialog.dart'],
      contains(
        'Widget build(BuildContext context) => '
        'const AlertDialog(title: Text(aboutLabel));',
      ),
    );
  });
}

/// The compile errors of the project at [project], resolved against the
/// Dart SDK at [sdkPath].
Future<List<Diagnostic>> _errorsIn(String project, String sdkPath) async {
  final collection = AnalysisContextCollection(
    includedPaths: [p.join(project, 'lib')],
    sdkPath: sdkPath,
  );
  final errors = <Diagnostic>[];
  for (final context in collection.contexts) {
    for (final path in context.contextRoot.analyzedFiles()) {
      if (!path.endsWith('.dart')) continue;
      final result = await context.currentSession.getErrors(path);
      if (result is ErrorsResult) {
        errors.addAll(
          result.diagnostics.where(
            (error) =>
                error.diagnosticCode.severity == DiagnosticSeverity.ERROR,
          ),
        );
      }
    }
  }
  return errors;
}
