part of 'view_dialog_review.dart';

/// A dialog a view builds itself: a `showDialog` call whose builder
/// returns a widget not declared outside the views, such as an inline
/// `AlertDialog`.
class ViewDialog {
  /// Creates the dialog [shows] opens at [location].
  const ViewDialog({
    required this.location,
    required this.shows,
    this.builds,
    this.owner,
    this.fix,
    this.noFix,
  });

  /// The widget the dialog's builder returns, such as `AlertDialog`; null
  /// when code can't tell, such as a builder passed by name.
  final String? builds;

  /// Extract Dialog: moves the dialog into its own widget in the dialogs
  /// folder, named by the user; null when code can't, saying why in
  /// [noFix].
  final SourceFix? fix;

  /// Why code can't extract the dialog; null when [fix] does.
  final String? noFix;

  /// Whether code can extract the dialog, through [fix].
  bool get canExtract => fix != null;

  /// Where the call opening the dialog is: the view's project-relative
  /// path, with `/` separators, and the call's line.
  final SourceLocation location;

  /// The class the call is in, a `State` named after its widget; null
  /// outside a class.
  final String? owner;

  /// The function opening the dialog, such as `showDialog`.
  final String shows;

  /// This dialog offering [fix], or saying in [noFix] why code can't
  /// extract it.
  ViewDialog withFix({SourceFix? fix, String? noFix}) => ViewDialog(
    location: location,
    shows: shows,
    builds: builds,
    owner: owner,
    fix: fix,
    noFix: noFix,
  );

  /// The dialog as a Markdown list item.
  String get markdown =>
      '- $summary: `$location`${noFix == null ? '' : ' ($noFix)'}';

  /// What the call does, such as `showDialog builds an AlertDialog in
  /// SettingsScreen`.
  String get summary => [
    shows,
    if (builds case final widget?) AnalyzerStrings.buildsWidget(widget),
    if (owner case final name?) AnalyzerStrings.inName(name),
  ].join(' ');
}
