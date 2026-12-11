part of 'view_dialog_analyzer.dart';

/// Writes the widget Extract Dialog creates from what a [_DialogCapture]
/// read: a `StatelessWidget` taking the captured values as fields and
/// building the dialog, its code rewritten to read them.
class _DialogWidgetCode {
  /// Writes the widget for the dialog [capture] read.
  const _DialogWidgetCode(this._capture);

  /// What the dialog reads from the view, and how its code changes.
  final _DialogCapture _capture;

  /// The new widget's code: [directives], then the class taking the
  /// captured values and building the dialog, written for [owner].
  String write(List<String> directives, String? owner) {
    final view = owner == null ? 'the view' : '`$owner`';
    final dialogNode = _capture.dialog;
    final dialog = TextEdit.applyAll(
      _capture.finder.unit.content.substring(dialogNode.offset, dialogNode.end),
      [
        for (final edit in _capture.replacements.values)
          TextEdit(
            edit.offset - dialogNode.offset,
            edit.length,
            edit.replacement,
          ),
      ],
    );
    final captures = _capture.captures.values;
    final name = SourceFix.widgetName;
    final parameters = [
      'super.key',
      for (final capture in captures) 'required this.${capture.name}',
    ];
    return [
      ...directives,
      '',
      '/// The dialog $view opens.',
      'class $name extends StatelessWidget {',
      '  /// Creates the dialog.',
      '  const $name({${parameters.join(', ')}});',
      for (final capture in captures) ...[
        '',
        '  /// What $view passes as `${capture.argument}`.',
        '  final ${capture.type} ${capture.name};',
      ],
      '',
      '  @override',
      '  Widget build(BuildContext ${_DialogCapture.contextName}) => $dialog;',
      '}',
      '',
    ].join('\n');
  }
}
