part of 'constants.dart';

/// The glyphs that stand for one kind of action wherever it is offered,
/// so a button tells at a glance who does the work.
class AppIcon {
  const AppIcon._();

  /// An action the AI does, such as Fix with AI or writing a commit
  /// message: the sparkles.
  static const IconData ai = Icons.auto_awesome;

  /// Emptying a view of what it shows, such as Clear Chat or the output's
  /// Clear: nothing on disk goes.
  static const IconData clear = Icons.clear_all;

  /// Closing a dialog, a bar or a view, such as the search bar or an
  /// open file: the cross.
  static const IconData close = Icons.close;

  /// Taking an entry out of a list, nothing on disk going, such as a
  /// recent project.
  static const IconData remove = Icons.remove_circle_outline;

  /// Help on what needs fixing and how, such as the caret's actions, an
  /// issue's How to Fix or the quality score's alert: the light bulb.
  static const IconData lightBulb = Icons.lightbulb;

  /// Removing what is on disk, such as a file, dead code or CocoaPods.
  static const IconData delete = Icons.delete_outline;

  /// A fix FIDE's own code makes at once, such as Fix, Fix All or
  /// Generate Previews: the magic wand.
  static const IconData fix = Icons.auto_fix_high;
}
