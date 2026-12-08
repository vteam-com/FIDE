part of 'view_dialog_analyzer.dart';

/// A value a dialog reads from the view building it, which the extracted
/// dialog takes as a field: a local, a field or method of the view, or
/// one of its widget's fields.
class _Capture {
  /// Creates the field [name] of type [type], passed [argument].
  const _Capture(this.name, this.type, this.argument);

  /// What the view passes, as written there: `l10n`, `_save`,
  /// `widget.title`.
  final String argument;

  /// The field's name in the dialog: `l10n`, `save`, `title`.
  final String name;

  /// The field's type, as written.
  final String type;
}
