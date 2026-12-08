import 'dart:io';

import 'package:fide/services/view_dialog_analyzer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// A screen opening an inline alert from its state, a dialog widget
/// declared apart, one built by a private widget of its own, and one
/// whose builder is passed by name.
const String _screen = '''
import 'package:flutter/material.dart';
import 'package:demo/dialogs/confirm_dialog.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  void _alert() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(title: Text('Hi')),
    );
  }

  void _confirm() {
    showDialog<bool>(context: context, builder: (_) => const ConfirmDialog());
  }

  void _own() {
    showDialog<void>(
      context: context,
      builder: (context) {
        return const _Picker();
      },
    );
  }

  void _named() {
    showDialog<void>(context: context, builder: _build);
  }

  void _ignored() {
    showDialog<void>(context: context, builder: (_) => AlertDialog()); // ignore: fcheck_view_dialog
  }

  Widget _build(BuildContext context) => const SizedBox();

  @override
  Widget build(BuildContext context) => const Scaffold();
}

class _Picker extends StatelessWidget {
  const _Picker();

  @override
  Widget build(BuildContext context) => const SizedBox();
}
''';

/// A dialog in its own file.
const String _confirmDialog = '''
import 'package:flutter/material.dart';

class ConfirmDialog extends StatelessWidget {
  const ConfirmDialog({super.key});

  @override
  Widget build(BuildContext context) => const AlertDialog();
}
''';

/// A widget, not a view, opening a dialog.
const String _button = '''
import 'package:flutter/material.dart';

class HelpButton extends StatelessWidget {
  const HelpButton({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: () => showDialog<void>(
      context: context,
      builder: (_) => const AlertDialog(),
    ),
    icon: const Icon(Icons.help),
  );
}
''';

void main() {
  late Directory project;

  setUp(() {
    project = Directory.systemTemp.createTempSync('view_dialog_');
    File(p.join(project.path, 'pubspec.yaml'))
        .writeAsStringSync('name: demo\n');
    for (final (path, content) in [
      ('lib/screens/home_screen.dart', _screen),
      ('lib/dialogs/confirm_dialog.dart', _confirmDialog),
      ('lib/widgets/help_button.dart', _button),
    ]) {
      File(p.join(project.path, path))
        ..createSync(recursive: true)
        ..writeAsStringSync(content);
    }
  });

  tearDown(() => project.deleteSync(recursive: true));

  test('lists the dialogs views build themselves, named after the widget', () {
    final review = const ViewDialogAnalyzer().analyze(project.path);

    expect(review.viewCount, 1);
    expect(
      [for (final dialog in review.dialogs) dialog.summary],
      [
        'showDialog builds AlertDialog in HomeScreen',
        'showDialog builds _Picker in HomeScreen',
        'showDialog in HomeScreen',
      ],
    );
    expect(review.dialogs.first.path, 'lib/screens/home_screen.dart');
    expect(review.dialogs.first.line, 13);
    expect(review.markdown, contains('`lib/screens/home_screen.dart:13`'));
  });
}
