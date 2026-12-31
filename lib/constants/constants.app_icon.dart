part of 'constants.dart';

/// The glyphs that stand for one kind of action wherever it is offered,
/// so a button tells at a glance who does the work.
class AppIcon {
  const AppIcon._();

  /// An action the AI does, such as Fix with AI or writing a commit
  /// message: the sparkles.
  static const IconData ai = Icons.auto_awesome;

  /// Running the tests the changes can break: a list playing.
  static const IconData runAffected = Icons.playlist_play;

  /// Emptying a view of what it shows, such as Clear Chat or the output's
  /// Clear: nothing on disk goes.
  static const IconData clear = Icons.clear_all;

  /// Recording what the app run does, such as its frames.
  static const IconData record = Icons.fiber_manual_record;

  /// Copying to the clipboard, such as a path, a name or an output.
  static const IconData copy = Icons.copy;

  /// Finding text in what a view shows, such as the editor's Find or the
  /// Architecture view's Find File: the magnifier.
  static const IconData find = Icons.search;

  /// Going to a file by its name, Go to File: a page under a magnifier,
  /// apart from [find] and the Search tab's text search.
  static const IconData goToFile = Icons.find_in_page_outlined;

  /// A command the palette runs, for one without a glyph of its own, such
  /// as a menu's: the key its shortcut starts with.
  static const IconData command = Icons.keyboard_command_key;

  /// Closing a dialog, a bar or a view, such as the search bar or an
  /// open file: the cross.
  static const IconData close = Icons.close;

  /// Taking an entry out of a list, nothing on disk going, such as a
  /// recent project.
  static const IconData remove = Icons.remove_circle_outline;

  /// Help on what needs fixing and how, such as the caret's actions or the
  /// quality score's alert: the light bulb.
  static const IconData lightBulb = Icons.lightbulb;

  /// Opening what reviews or fixes a row in full, such as an issue's How
  /// to Fix or a measure's view: the chevron at the row's end.
  static const IconData review = Icons.chevron_right;

  /// Fitting a canvas's content in its view, such as a graph.
  static const IconData fit = Icons.fit_screen_outlined;

  /// Removing what is on disk, such as a file, dead code or CocoaPods.
  static const IconData delete = Icons.delete_outline;

  /// Listing what a check flags as right, such as Accept Word: the check
  /// mark.
  static const IconData accept = Icons.check;

  /// Putting an entry into a list, nothing written in the code: Stage,
  /// Stage All, Add Watch.
  static const IconData add = Icons.add;

  /// What the code writes more than once: the Repeated Widget Settings
  /// review, the Repeated Strings.
  static const IconData repeated = Icons.repeat;

  /// The text the app shows: the Strings tab, a string of the interface.
  static const IconData appText = Icons.font_download_outlined;

  /// Leaving code out of a check, written in the code: Ignore in Code,
  /// Ignore in Coverage.
  static const IconData ignore = Icons.visibility_off_outlined;

  /// Searching the text of the project's files, the Search tab and
  /// Search in Files: lines under a magnifier, apart from [find].
  static const IconData searchInFiles = Icons.manage_search;

  /// A fix FIDE's own code makes at once, such as Fix, Fix All or
  /// Generate Previews: the magic wand.
  static const IconData fix = Icons.auto_fix_high;

  /// Opens a file, or a place in it, in FIDE's editor.
  static const IconData openInFide = Icons.edit_note;

  /// Opening a page on a web site in the system browser, such as a
  /// package's on pub.dev or Ollama's list of models: the globe.
  static const IconData openOnSite = Icons.public;

  /// Downloading what FIDE needs from the internet, such as an Ollama
  /// model: apart from the editor's Save and the Git tab's Pull.
  static const IconData download = Icons.download_for_offline_outlined;

  /// Picking a file or a folder on disk, such as a master image or a
  /// project's parent folder: Apple's `Choose…`, apart from opening one.
  static const IconData choose = Icons.more_horiz;

  /// Undoing changes not yet saved or committed, such as the Git tab's
  /// Discard or an audio edit's.
  static const IconData discard = Icons.undo;

  /// Wrapping long lines in a view, such as an output or a diff.
  static const IconData wrap = Icons.wrap_text;

  /// Starting over, such as Hot Restart or restarting the previews.
  static const IconData restart = Icons.restart_alt;

  /// Starts or resumes the app: the title bar's Play and the Run & Debug
  /// tab's Debug, starting a debug run, and the debug toolbar's Continue.
  static const IconData play = Icons.play_arrow_rounded;

  /// Play crossed out: the title bar's Play while a debug run can't start,
  /// the project lacking the platform or the computer unable to build it.
  static const IconData playBlocked = Icons.play_disabled_rounded;

  /// Stops a running task or app: a task button's Stop, the debug
  /// toolbar's.
  static const IconData stop = Icons.stop_rounded;

  /// A line the debugger pauses at, in the editor's gutter and the
  /// Breakpoints list.
  static const IconData breakpoint = Icons.circle;

  /// Turning on the app's select mode, where a tap picks the widget
  /// under it (the widget inspector's Select Widget Mode).
  static const IconData selectWidget = Icons.ads_click;

  /// Clean, deleting what builds write (`flutter clean`): the Run & Debug
  /// tab's and the Packages tab's disk usage rows alike.
  static const IconData clean = Icons.cleaning_services_rounded;

  /// Putting things in order: Sort Members, Sort Dependencies and the
  /// Spelling card's A to Z order.
  static const IconData sort = Icons.sort_by_alpha;

  /// Go Back, to the place shown before.
  static const IconData goBack = Icons.arrow_back;

  /// Go Forward, to the place gone back from.
  static const IconData goForward = Icons.arrow_forward;

  /// Sending the AI prompt.
  static const IconData send = Icons.send;

  /// Open Existing Project, wherever offered.
  static const IconData openProject = Icons.folder_open;

  /// What was opened lately: Recent Files, Recent Projects.
  static const IconData recent = Icons.history;

  /// Updating FIDE: the title bar's Update and the Settings' Updates.
  static const IconData update = Icons.system_update_alt;

  /// Show in Context: an output line shown again among all the others,
  /// apart from Expand All Regions' unfold glyph.
  static const IconData showInContext = Icons.vertical_align_center;
}
