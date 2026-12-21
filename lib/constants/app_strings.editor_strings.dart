// ignore: fcheck_hardcoded_strings

part of 'app_strings.dart';

/// Text of the editor and the files around it: the Explorer, Search, the
/// terminal, previews, images, fonts and sounds.
class EditorStrings {
  EditorStrings._();

  /// The `Recent Files` text: the files the open project showed last,
  /// listed in the Info tab while nothing is selected.
  static const String recentFiles = 'Recent Files';

  /// The `Reopen All` text.
  static const String reopenAll = 'Reopen All';

  /// The `Project Overview` text: the center view answering what to do
  /// next.
  static const String projectOverview = 'Project Overview';

  /// The `Color` text: a label naming a color.
  static const String color = 'Color';

  /// The `−` text marking a deleted diff line, a minus sign rather than a
  /// hyphen, as wide as the `+` of `DiffLine.addedSign`.
  static const String diffDeletedMark = '\u2212';

  /// The `Discard Change` text: a diff's change put back as committed.
  static const String discardChange = 'Discard Change';

  /// The `Fix Size in Code: the code sets this size; resize the preview or switch its width or height to change it` text.
  static const String previewSizeInCode =
      'Fix Size in Code: the code sets this size; resize the preview or switch its width or height to change it';

  /// The `Match Case` text.
  static const String matchCase = 'Match Case';

  /// The `Match Whole Word` text.
  static const String matchWholeWord = 'Match Whole Word';

  /// The `Replace` text.
  static const String replace = 'Replace';

  /// The `Replace All` text.
  static const String replaceAll = 'Replace All';

  /// The `Widget` text: a label naming a widget class.
  static const String widget = 'Widget';

  /// The action searching the project for a name.
  static const String searchInFiles = 'Search in Files';

  /// The `Markdown` text.
  static const String markdown = 'Markdown';

  /// The `Modified` text.
  static const String modified = 'Modified';

  /// The `New name` text.
  static const String newName = 'New name';

  /// The `No file selected` text.
  static const String noFileSelected = 'No file selected';

  /// The `No Previews` text.
  static const String noPreviews = 'No Previews';

  /// The `Original` text.
  static const String original = 'Original';

  /// The `Rename…` menu item, opening the prompt for the new name.
  static const String renameMenu = 'Rename…';

  /// The `Rename` button, confirming the new name.
  static const String renameAction = 'Rename';

  /// Why a file shown as a placeholder, its text unread, is never saved.
  static const String unreadableNotSaved =
      'Its text could not be read, so saving would overwrite it';

  /// The text shown in place of a file that could not be read.
  static const String fileNotLoaded = '// Error loading file\n';

  /// Why the analyzer could not read [path].
  static String cantAnalyze(String path) => "Can't analyze $path";

  /// Why a request to the project's analysis got no answer: it stopped,
  /// such as when the project closed.
  static const String analysisEnded = 'The analysis stopped before answering';

  /// Where a move takes an entry dropped below the Explorer's rows.
  static const String theProjectFolder = 'the project folder';

  /// The step of moving [name] into [into].
  static String movingInto(String name, String into) =>
      'Moving $name into $into…';

  /// What moving the entry at [from] into [into] does, asked before it
  /// runs.
  static String moveConfirmation(String from, String into) =>
      'Moves $from into $into; every import, export and part naming a '
      'Dart file it moves follows it.';

  /// The action named in a failed move of [name].
  static String moveAction(String name) => 'move $name';

  /// The outcome of moving [name] into [into], [pointed] naming the files
  /// pointed at it, if any.
  static String movedInto(String name, String into, String? pointed) =>
      'Moved $name into $into${pointed == null ? '' : ', pointing $pointed at it'}';

  /// Why the previews failed when their host stopped by itself.
  static const String previewHostStopped = 'The preview host stopped.';

  /// Why a file whose text couldn't be read is not formatted nor edited.
  static const String unreadableNotEdited =
      'Its text could not be read, so it is not edited';

  /// The task failing to write previews, as `Failed to …` says it.
  static const String generatePreviewsTask = 'generate previews';

  /// The task failing to write a preview's size, as `Failed to …` says it.
  static const String fixPreviewSizeTask = 'fix the preview size';

  /// Why previews were not written: the file changed while they were
  /// generated from it.
  static const String previewFileChanged =
      'The file changed while its previews were generated: try again';

  /// Why a change planned across files wrote nothing: [name] was edited
  /// while it was planned.
  static String editedMeanwhile(String name) =>
      '$name was edited meanwhile, so nothing was changed';

  /// Why [command] failed when it says nothing: the [code] it exited with.
  static String commandExited(String command, int code) =>
      '$command exited with code $code';

  /// Opening a file in the app the system opens its type with.
  static const String openInDefaultApp = 'Open in Default App';

  /// Showing a file in the Explorer tab's tree.
  static const String revealInFideExplorer = 'Reveal in FIDE Explorer';

  /// Showing a file in the Organized tab's tree.
  static const String revealInFideOrganized = 'Reveal in FIDE Organized';

  /// Showing a file's findings in the Analyzer tab.
  static const String revealInFideAnalyzer = 'Reveal in FIDE Analyzer';

  /// Showing a file in the system's file manager, whose name follows.
  static const String revealIn = 'Reveal in';

  /// Copying a file's absolute path.
  static const String copyFullPath = 'Copy Full Path';

  /// Copying a file's path within the project.
  static const String copyRelativePath = 'Copy Relative Path';

  /// Copying a file's name.
  static const String copyName = 'Copy Name';

  /// Told once a file's absolute path is copied.
  static const String fullPathCopied = 'Full path copied to clipboard';

  /// Told once a file's path within the project is copied.
  static const String relativePathCopied = 'Relative path copied to clipboard';

  /// Told once a file's name is copied.
  static const String nameCopied = 'Name copied to clipboard';

  /// The action failing to open a file, as `Failed to open …` says it.
  static const String openVerb = 'open';

  /// The action failing to reveal a file, as `Failed to reveal …` says it.
  static const String revealVerb = 'reveal';

  /// The `Starting the previews: the first start compiles the project` text.
  static const String previewsStarting =
      'Starting the previews: the first start compiles the project';

  /// The `Delete` text.
  static const String delete = 'Delete';

  /// The places calling a declaration, as the Info tab lists them.
  static const String callers = 'Callers';

  /// The outline's action listing a declaration's [callers].
  static const String showCallers = 'Show Callers';

  /// Playing a sound.
  static const String play = 'Play';

  /// The audio editor's trim control.
  static const String trim = 'Trim';

  /// The audio editor's speed control.
  static const String speed = 'Speed';

  /// The audio editor's pitch control.
  static const String pitch = 'Pitch';

  /// A sound of one channel.
  static const String mono = 'Mono';

  /// A sound of two channels.
  static const String stereo = 'Stereo';

  /// A sound of [count] channels.
  static String channels(int count) => '$count channels';

  /// The editor header's note on a file with changes not saved.
  static const String unsavedChanges = 'Unsaved Changes';

  /// The editor header's toggle showing the file's Git diff.
  static const String showDiffView = 'Show Diff View';

  /// The editor header's toggle rendering a Markdown file.
  static const String viewAsMarkdown = 'View as Markdown';

  /// Stepping back to a diff's previous change.
  static const String previousChange = 'Previous Change';

  /// Stepping on to a diff's next change.
  static const String nextChange = 'Next Change';

  /// Where a list of places is at: [position] of [count], such as `2 of 5`.
  static String positionOf(int position, int count) => '$position of $count';

  /// The editor's find field's hint.
  static const String findInFile = 'Find in file…';

  /// Showing the replace field.
  static const String showReplace = 'Show Replace';

  /// Hiding the replace field.
  static const String hideReplace = 'Hide Replace';

  /// The replace field's hint.
  static const String replaceWith = 'Replace with…';

  /// The hint of the Go to File palette's query box.
  static const String searchFilesByName = 'Search files by name';

  /// The Go to File palette when no file matches.
  static const String noMatchingFiles = 'No matching files';

  /// The tooltip of a folder's count of entries.
  static const String filesInTheFolder = 'Files in the folder';

  /// The old side of an image diff when HEAD lacks the image.
  static const String notInHead = 'Not in HEAD';

  /// An image diff's caption: the [share] of its pixels changed.
  static String pixelsChanged(String share) => '$share of pixels changed';

  /// An image's size in pixels.
  static String pixelSize(int width, int height) => '$width × $height px';

  /// The outline's row of a file it can't parse.
  static const String parseError = 'Parse error';

  /// The note of [parseError]: [error], then how to parse again.
  static String parseErrorNote(String error) =>
      '$error\n\nClick to parse again';

  /// The tooltip of the count of [widgets] a widget builds, counted.
  static String buildsWidgets(String widgets) => 'Builds $widgets';

  /// The outline's action removing a widget.
  static const String removeWidget = 'Remove Widget';

  /// The outline's action swapping a widget with its parent.
  static const String swapWithParent = 'Swap with Parent';

  /// The outline's action moving a widget up among its siblings.
  static const String moveUp = 'Move Up';

  /// The outline's action moving a widget down among its siblings.
  static const String moveDown = 'Move Down';

  /// The outline's action wrapping a widget in [wrapper].
  static String wrapWith(String wrapper) => 'Wrap with $wrapper';

  /// The outline's action wrapping a widget in one the user names.
  static const String wrapWithWidget = 'Wrap with Widget…';

  /// Wrapping a widget.
  static const String wrap = 'Wrap';

  /// The title of the prompt wrapping the widget [name].
  static String wrapNamed(String name) => 'Wrap $name';

  /// The hint of the prompt wrapping a widget.
  static const String enterWidgetClassName = 'Enter the widget class name';

  /// [name] typed to wrap a widget is no widget's.
  static String notAWidgetName(String name) => '$name is not a widget name';

  /// Editing a widget from the outline, as a failure names it.
  static const String editTheWidget = 'edit the widget';

  /// The tooltip of a preview's title, opening [function] in the editor.
  static String showInEditor(String function) => 'Show $function in the editor';

  /// A preview the host has not rendered yet.
  static const String notRenderedYet = 'Not rendered yet';

  /// A preview's length following its content.
  static const String auto = 'Auto';

  /// A preview's width.
  static const String width = 'Width';

  /// A preview's height.
  static const String height = 'Height';

  /// A fixed preview length's tooltip: [name] is [length], a click makes
  /// it Auto, the grip [grip] the preview resizes it.
  static String fixedLengthTooltip(String name, int length, String grip) =>
      '$name: $length. Click for Auto, or drag the grip $grip the preview';

  /// Where the width's grip is.
  static const String gripOnTheRightOf = 'on the right of';

  /// Where the height's grip is.
  static const String gripUnder = 'under';

  /// An Auto preview length's tooltip: [name] is Auto, [why], a click
  /// fixing it at [fit].
  static String autoLengthTooltip(String name, String why, int fit) =>
      '$name: Auto, $why. Click to fix it at $fit, to fit';

  /// Why a preview's width is Auto: it follows the panel.
  static const String followsThePanel = 'follows the panel';

  /// Why a preview's width is Auto: it fits its content.
  static const String fitsItsContent = 'fits its content';

  /// Why a preview's height is Auto: a default.
  static const String defaultHeight = 'a default, as it has no natural height';

  /// Why a preview's height is Auto: its natural height.
  static const String naturalHeight = 'its natural height';

  /// A preview laid out empty, at [width] × [height].
  static String rendersNothing(int width, int height) =>
      'Renders nothing ($width × $height): the widget builds an empty box '
      'here, as when it hides until a state or scope it reads is set';

  /// Fix Size in Code's tooltip, writing [argument], or no size.
  static String fixSizeInCode(String? argument) =>
      'Fix Size in Code: writes ${argument ?? 'no size, both Auto'}';

  /// The Preview tab's action starting its previews again.
  static const String restartPreviews = 'Restart Previews';

  /// The Preview tab with no Dart file selected.
  static const String selectDartFileToPreview =
      'Select a Dart file to preview its widgets';

  /// The Preview tab on a part file.
  static const String partFileToPreview =
      'This file is a part: select its library to preview it';

  /// Generate Previews' tooltip: a preview added for [widgets], counted.
  static String addPreviewsFor(String widgets) =>
      'Add a preview for $widgets without one';

  /// The Preview tab's filter hint.
  static const String filterPreviews = 'Filter previews…';

  /// The output of previews that failed.
  static const String previewFailed = 'Preview Failed';

  /// The errors the previews reported.
  static const String previewErrors = 'Preview Errors';

  /// [file] has no widget to preview.
  static String noWidgetToPreview(String file) =>
      '$file has no widget to preview';

  /// The widget [name] has no preview yet.
  static String noPreviewYet(String name) => '$name has no preview yet';

  /// [widgets], counted, in [file] have no preview yet.
  static String noPreviewsYetIn(String widgets, String file) =>
      '$widgets in $file have no preview yet';

  /// The file shown, starting a sentence.
  static const String thisFileCapitalized = 'This file';

  /// The file shown, within a sentence.
  static const String thisFile = 'this file';

  /// The Preview tab's action adding the file's missing previews.
  static const String generatePreviews = 'Generate Previews';

  /// Playing a sound, as a failure names it.
  static const String playTheSound = 'play';

  /// A pitch of [semitones], signed, in semitones.
  static String semitones(String semitones) => '$semitones st';

  /// A sample rate of [kilohertz].
  static String kilohertz(String kilohertz) => '$kilohertz kHz';

  /// The `parse the file` text.
  static const String parseTheFile = 'parse the file';

  /// The `Finding the project's previews` text.
  static const String findingTheProjectsPreviews =
      "Finding the project's previews";

  /// The `The project's lib folder has no widget preview` text.
  static const String theProjectsLibFolderHas =
      "The project's lib folder has no widget preview";

  /// The `{widget}: FIDE can't build its arguments` text, given its values.
  static String widgetFideCantBuildItsArguments(String widget) =>
      "$widget: FIDE can't build its arguments";

  /// The `{widget}: FIDE can't build its {type}` text, given its values.
  static String widgetFideCantBuildItsType(String widget, String type) =>
      "$widget: FIDE can't build its $type";

  /// The `read the image` text.
  static const String readTheImage = 'read the image';

  /// The `Format` text.
  static const String format = 'Format';

  /// The `Image` text.
  static const String image = 'Image';

  /// The `Dimensions` text.
  static const String dimensions = 'Dimensions';

  /// The `Aspect ratio` text.
  static const String aspectRatio = 'Aspect ratio';

  /// The `Megapixels` text.
  static const String megapixels = 'Megapixels';

  /// The `Frames` text.
  static const String frames = 'Frames';

  /// The `Mode` text.
  static const String mode = 'Mode';

  /// The `Bit depth` text.
  static const String bitDepth = 'Bit depth';

  /// The `{bits} bits per channel` text, given its values.
  static String bitsBitsPerChannel(int bits) => '$bits bits per channel';

  /// The `Transparency` text.
  static const String transparency = 'Transparency';

  /// The `None (no alpha channel)` text.
  static const String noneNoAlphaChannel = 'None (no alpha channel)';

  /// The `Alpha channel, every pixel opaque` text.
  static const String alphaChannelEveryPixelOpaque =
      'Alpha channel, every pixel opaque';

  /// The `{value}% of pixels` text, given its values.
  static String valueOfPixels(String value) => '$value% of pixels';

  /// The `Dominant colors` text.
  static const String dominantColors = 'Dominant colors';

  /// The `{format} details` text, given its values.
  static String formatDetails(String format) => '$format details';

  /// The `Called through the member it overrides` text.
  static const String calledThroughTheMemberIt =
      'Called through the member it overrides';

  /// The `Finding callers…` text.
  static const String findingCallers = 'Finding callers…';

  /// The `Nothing calls it` text.
  static const String nothingCallsIt = 'Nothing calls it';

  /// The `Calls` text.
  static const String calls = 'Calls';

  /// The `Finding calls…` text.
  static const String findingCalls = 'Finding calls…';

  /// The `Calls nothing the project declares` text.
  static const String callsNothingTheProjectDeclares =
      'Calls nothing the project declares';

  /// The `{className} preview` text, given its values.
  static String classNamePreview(String className) => '$className preview';

  /// The `Terminal started (macOS zsh) in project: {workingDirectory}` text, given its values.
  static String terminalStartedMacOSZshInProject(String? workingDirectory) =>
      'Terminal started (macOS zsh) in project: $workingDirectory\r\n';

  /// The `Project closed. Terminal stopped.` text.
  static const String projectClosedTerminalStopped =
      'Project closed. Terminal stopped.\r\n';

  /// The `Load a project to start the terminal.` text.
  static const String loadAProjectToStart =
      'Load a project to start the terminal.\r\n';

  /// The `Go to Definition reads Dart files only` text.
  static const String goToDefinitionReadsDart =
      'Go to Definition reads Dart files only';

  /// The `No diff data available` text.
  static const String noDiffDataAvailable = 'No diff data available';

  /// The `File formatted successfully` text.
  static const String fileFormattedSuccessfully = 'File formatted successfully';

  /// The `format the file` text.
  static const String formatTheFile = 'format the file';

  /// The `Not a Git repository` text.
  static const String notAGitRepository = 'Not a Git repository';

  /// The `No changes to show` text.
  static const String noChangesToShow = 'No changes to show';

  /// The `get the diff` text.
  static const String getTheDiff = 'get the diff';

  /// The `Saved {name}` text, given its values.
  static String savedName(String name) => 'Saved $name';

  /// The `save {name}` text, given its values.
  static String saveName(String name) => 'save $name';

  /// The `{currentFile} is not a text file the editor can open` text, given its values.
  static String currentFileIsNotATextFile(String currentFile) =>
      '$currentFile is not a text file the editor can open';

  /// The `{fontSize} pt` text, given its values.
  static String fontSizePt(int fontSize) => '$fontSize pt';

  /// The `Files without an extension are not yet supported` text.
  static const String filesWithoutAnExtensionAre =
      'Files without an extension are not yet supported';

  /// The `The file type .{extension} is not yet supported` text, given its values.
  static String theFileTypeExtensionIsNot(String extension) =>
      'The file type .$extension is not yet supported';

  /// The `Open it as plain text to view and edit it without highlig…` text.
  static const String openItAsPlainText =
      'Open it as plain text to view and edit it without highlighting';

  /// The `Open as Plain Text` text.
  static const String openAsPlainText = 'Open as Plain Text';

  /// The `Request support for this type at {issuesUrl}` text, given its values.
  static String requestSupportForThisTypeAt(String issuesUrl) =>
      'Request support for this type at $issuesUrl';

  /// The `Diff View` text.
  static const String diffView = 'Diff View';

  /// The `Collapse All Regions` text.
  static const String collapseAllRegions = 'Collapse All Regions';

  /// The `Expand All Regions` text.
  static const String expandAllRegions = 'Expand All Regions';

  /// The `Ln {currentLineNumber}` text, given its values.
  static String lnCurrentLineNumber(int currentLineNumber) =>
      'Ln $currentLineNumber';

  /// The `Col {currentColumnNumber}` text, given its values.
  static String colCurrentColumnNumber(int currentColumnNumber) =>
      'Col $currentColumnNumber';

  /// The `{value} of {matchCount}` text, given its values.
  static String valueOfMatchCount(int value, int matchCount) =>
      '$value of $matchCount';

  /// The `Are you sure you want to delete "{nodeName}"? This action…` text, given its values.
  static String areYouSureYouWantTo(String nodeName) =>
      'Are you sure you want to delete "$nodeName"? This action cannot '
      'be undone.';

  /// The `Deleted "{nodeName}"` text, given its values.
  static String deletedNodeName(String nodeName) => 'Deleted "$nodeName"';

  /// The `New Folder` text.
  static const String newFolder = 'New Folder';

  /// The `New File` text.
  static const String newFile = 'New File';

  /// The `Folder name` text.
  static const String folderName = 'Folder name';

  /// The `File name` text.
  static const String fileName = 'File name';

  /// The `Enter folder name` text.
  static const String enterFolderName = 'Enter folder name';

  /// The `Enter file name (e.g., main.dart)` text.
  static const String enterFileNameEG = 'Enter file name (e.g., main.dart)';

  /// The `A {kind} with this name already exists` text, given its values.
  static String aKindWithThisNameAlready(String kind) =>
      'A $kind with this name already exists';

  /// The `Created {kind} "{result}"` text, given its values.
  static String createdKindResult(String kind, String result) =>
      'Created $kind "$result"';

  /// The `create the {kind}` text, given its values.
  static String createTheKind(String kind) => 'create the $kind';

  /// The `Search in lib/` text.
  static const String searchInLib = 'Search in lib/';

  /// The `Type text and press Return to search lib/` text.
  static const String typeTextAndPressReturn =
      'Type text and press Return to search lib/';

  /// The `No results for "{query}"` text, given its values.
  static String noResultsForQuery(String query) => 'No results for "$query"';

  /// The `{narrowing} narrowed the search` text, given its values.
  static String narrowingNarrowedTheSearch(String narrowing) =>
      '$narrowing narrowed the search';

  /// The `Replace every "{query}" with "{replacement}" in {files}?` text, given its values.
  static String replaceEveryQueryWithReplacementIn(
    String query,
    String replacement,
    String files,
  ) => 'Replace every "$query" with "$replacement" in $files?';

  /// The `{localized} more not listed; narrow the search to see them` text, given its values.
  static String localizedMoreNotListedNarrowThe(String localized) =>
      '$localized more not listed; narrow the search to see them';

  /// The `refresh the project tree` text.
  static const String refreshTheProjectTree = 'refresh the project tree';

  /// The `New File…` text.
  static const String newFileEllipsis = 'New File…';

  /// The `New Folder…` text.
  static const String newFolderEllipsis = 'New Folder…';

  /// The `The Organized tab doesn't list this file` text.
  static const String theOrganizedTabDoesntList =
      "The Organized tab doesn't list this file";

  /// The `Assets` text.
  static const String assets = 'Assets';

  /// The `app icon problem` text.
  static const String appIconProblem = 'app icon problem';

  /// The `Split {nodeName}? It declares {items}: each widget's Stat…` text, given its values.
  static String splitNodeNameItDeclaresItemsEach(
    String nodeName,
    String items,
  ) =>
      "Split $nodeName? It declares $items: each widget's State "
      "becomes private, every other public class but one moves into "
      "its own file, and imports are updated across the project.";

  /// The `Split` text.
  static const String split = 'Split';

  /// The `Swipe` text.
  static const String swipe = 'Swipe';

  /// The `Onion` text.
  static const String onion = 'Onion';

  /// The `Difference` text.
  static const String difference = 'Difference';

  /// The `extension type` text.
  static const String extensionType = 'extension type';

  /// The `enum value` text.
  static const String enumValue = 'enum value';

  /// The `Views` text.
  static const String views = 'Views';

  /// The `Dialogs` text.
  static const String dialogs = 'Dialogs';

  /// The `Services` text.
  static const String services = 'Services';

  /// The `Controllers` text.
  static const String controllers = 'Controllers';

  /// The `Models` text.
  static const String models = 'Models';

  /// The `Black on white` text.
  static const String blackOnWhite = 'Black on white';

  /// The `White on black` text.
  static const String whiteOnBlack = 'White on black';

  /// The `Current File` text.
  static const String currentFile = 'Current File';

  /// The `Project` text.
  static const String project = 'Project';

  /// The `Replaced {occurrences}` text, given its values.
  static String replacedOccurrences(String occurrences) =>
      'Replaced $occurrences';

  /// The `Replaced {occurrences} in {files}` text, given its values.
  static String replacedOccurrencesInFiles(String occurrences, String files) =>
      'Replaced $occurrences in $files';

  /// The `Transparent` text.
  static const String transparent = 'Transparent';

  /// The `Black` text.
  static const String black = 'Black';

  /// The `White` text.
  static const String white = 'White';

  /// The `Blend` text.
  static const String blend = 'Blend';

  /// The `Images` text.
  static const String images = 'Images';

  /// The `Fonts` text.
  static const String fonts = 'Fonts';

  /// The `Animations` text.
  static const String animations = 'Animations';

  /// The `Audio` text.
  static const String audio = 'Audio';

  /// The `Video` text.
  static const String video = 'Video';

  /// The `Other` text.
  static const String other = 'Other';

  /// The `{path} (deleted)` text, given its values.
  static String pathDeleted(String path) => '$path (deleted)';

  /// The `{path} (new)` text, given its values.
  static String pathNew(String path) => '$path (new)';

  /// The `Folders` text.
  static const String folders = 'Folders';

  /// The `Organized` text.
  static const String organized = 'Organized';

  /// The `Layers` text.
  static const String layers = 'Layers';

  /// The `Rename {name}` text, given its values.
  static String renameName(String name) => 'Rename $name';

  /// The `Enter the new name` text.
  static const String enterTheNewName = 'Enter the new name';

  /// The `Renamed {name} to {newName}` text, given its values.
  static String renamedNameToNewName(String name, String newName) =>
      'Renamed $name to $newName';

  /// The `Renamed {name} to {newName} in {files}` text, given its values.
  static String renamedNameToNewNameInFiles(
    String name,
    String newName,
    String files,
  ) => 'Renamed $name to $newName in $files';

  /// The `Open File` text.
  static const String openFile = 'Open File';

  /// The `Line number` text.
  static const String lineNumber = 'Line number';

  /// The `Enter line number` text.
  static const String enterLineNumber = 'Enter line number';

  /// The `Go` text.
  static const String go = 'Go';

  /// The `Please enter a valid line number` text.
  static const String pleaseEnterAValidLine =
      'Please enter a valid line number';

  /// The `File Manager` text.
  static const String fileManager = 'File Manager';

  /// The `Renamed {qualifiedName} ({declaredIn}:{line}) to {name} i…` text, given its values.
  static String renamedDeclaration(
    String qualifiedName,
    String declaredIn,
    int line,
    String name,
    String files,
  ) =>
      'Renamed $qualifiedName ($declaredIn:$line) to $name in $files, '
      'checked to compile:';

  /// The `Finder` text.
  static const String finder = 'Finder';

  /// The `Renaming` text.
  static const String renaming = 'Renaming';

  /// The `Moved` text.
  static const String moved = 'Moved';

  /// The `{verb} from {movedFrom}` text, given its values.
  static String verbFromMovedFrom(String verb, String movedFrom) =>
      '$verb from $movedFrom';

  /// The `empty folder` text.
  static const String emptyFolder = 'empty folder';

  /// The `Failed to load image` text.
  static const String failedToLoadImage = 'Failed to load image';

  /// The `The image file may be corrupted or unsupported` text.
  static const String theImageFileMayBe =
      'The image file may be corrupted or unsupported';

  /// The `Formatting is currently only supported for {files} files` text.
  static String formattingOnlySupportedFor(String files) =>
      'Formatting is currently only supported for $files files';

  /// The `Access denied: {nodeName}` text, given its values.
  static String accessDeniedNodeName(String nodeName) =>
      'Access denied: $nodeName';

  /// The `Failed to load directory: {nodeName}` text, given its values.
  static String failedToLoadDirectoryNodeName(String nodeName) =>
      'Failed to load directory: $nodeName';

  /// The `{from} is gone: check again` text, given its values.
  static String fromIsGoneCheckAgain(String from) =>
      '$from is gone: check again';

  /// The `{to} already exists` text, given its values.
  static String toAlreadyExists(String to) => '$to already exists';

  /// The `{nodeName} changed since it was outlined` text, given its values.
  static String nodeNameChangedSinceItWasOutlined(String nodeName) =>
      '$nodeName changed since it was outlined';

  /// The `Can't open this sound` text.
  static const String cantOpenThisSound = "Can't open this sound";

  /// The `The quick brown fox jumps over the lazy dog` text.
  static const String theQuickBrownFoxJumps =
      'The quick brown fox jumps over the lazy dog';

  /// The `Bold` text.
  static const String bold = 'Bold';

  /// The `Italic` text.
  static const String italic = 'Italic';

  /// The `Underline` text.
  static const String underline = 'Underline';

  /// The `Strikethrough` text.
  static const String strikethrough = 'Strikethrough';

  /// The `Can't open this font` text.
  static const String cantOpenThisFont = "Can't open this font";

  /// The `A file or folder with this name already exists` text.
  static const String aFileOrFolderWith =
      'A file or folder with this name already exists';

  /// The `Search Failed` text.
  static const String searchFailed = 'Search Failed';

  /// The `Replacing every "{query}"…` text, given its values.
  static String replacingEveryQuery(String query) =>
      'Replacing every "$query"…';

  /// The `{sourceFileCount} files define {publicClassCount} public…` text, given its values.
  static String filesDefinePublicClasses(
    int sourceFileCount,
    int publicClassCount,
  ) =>
      '$sourceFileCount files define $publicClassCount public classes; '
      'expected one public class per file';

  /// The `{multiClassFileCount} files in this folder define more th…` text, given its values.
  static String folderFilesDefineSeveralClasses(int multiClassFileCount) =>
      '$multiClassFileCount files in this folder define more than one '
      'public class; expected one public class per file';

  /// The `Defines {items}; expected one per file, a widget's State…` text, given its values.
  static String definesItemsExpectedOnePerFile(String items) =>
      "Defines $items; expected one per file, a widget's State private "
      "beside it";

  /// The `Split {nodeName}` text, given its values.
  static String splitNodeName(String nodeName) => 'Split $nodeName';

  /// The `Planning the split of {nodeName}…` text, given its values.
  static String planningTheSplitOfNodeName(String nodeName) =>
      'Planning the split of $nodeName…';

  /// The `Dart, JSON, and ARB` text.
  static const String dartJsonAndArb = 'Dart, JSON, and ARB';

  /// The `Not a WAV file` text.
  static const String notAWavFile = 'Not a WAV file';

  /// The `WAV file without format or samples` text.
  static const String wavFileWithoutFormatOr =
      'WAV file without format or samples';

  /// The `Unsupported WAV format {code} with {bits} bits` text, given its values.
  static String unsupportedWavFormatCodeWithBits(int code, int bits) =>
      'Unsupported WAV format $code with $bits bits';

  /// The `it is not passed to a field of a class` text.
  static const String itIsNotPassedTo =
      'it is not passed to a field of a class';

  /// The `{name} is not a final instance field` text, given its values.
  static String nameIsNotAFinalInstance(String name) =>
      '$name is not a final instance field';

  /// The `{name} is not a String` text, given its values.
  static String nameIsNotAString(String name) => '$name is not a String';

  /// The `{name} has no String type to change` text, given its values.
  static String nameHasNoStringTypeTo(String name) =>
      '$name has no String type to change';

  /// The `{name} is read without a BuildContext at {path}:{first}` text, given its values.
  static String nameIsReadWithoutABuildContext(
    String name,
    String path,
    int first,
  ) => '$name is read without a BuildContext at $path:$first';

  /// The `{name} is assigned at {path}:{first}` text, given its values.
  static String nameIsAssignedAtPathFirst(
    String name,
    String path,
    int first,
  ) => '$name is assigned at $path:$first';

  /// The `it is not passed as an argument` text.
  static const String itIsNotPassedAs = 'it is not passed as an argument';

  /// The `{path} is outside the project` text, given its values.
  static String pathIsOutsideTheProject(String path) =>
      '$path is outside the project';

  /// The `No such font file` text.
  static const String noSuchFontFile = 'No such font file';

  /// The `Not a TrueType or OpenType font` text.
  static const String notATrueTypeOrOpenType =
      'Not a TrueType or OpenType font';

  /// The `A newer lookup replaced this one` text.
  static const String aNewerLookupReplacedThis =
      'A newer lookup replaced this one';

  /// The `Converting .{fileExtensionOf} to .{extension} audio needs…` text, given its values.
  static String audioConversionNeedsFfmpeg(
    String fileExtensionOf,
    String extension,
  ) => 'Converting .$fileExtensionOf to .$extension audio needs ffmpeg';

  /// The `{filePath} isn't in the project` text, given its values.
  static String filePathIsntInTheProject(String filePath) =>
      "$filePath isn't in the project";

  /// The `No name to go to at the caret` text.
  static const String noNameToGoTo = 'No name to go to at the caret';

  /// The `{displayName} is declared outside the project{value}` text, given its values.
  static String declaredOutsideTheProject(String displayName, String value) =>
      '$displayName is declared outside the project$value';

  /// The `No name to rename at the caret` text.
  static const String noNameToRenameAt = 'No name to rename at the caret';

  /// The `{displayName} isn't declared in the project as a class, f…` text, given its values.
  static String notDeclaredInTheProject(String displayName) =>
      "$displayName isn't declared in the project as a class, "
      "function, method or variable";

  /// The `"{newName}" isn't a valid Dart name` text, given its values.
  static String newNameIsntAValidDartName(String newName) =>
      '"$newName" isn\'t a valid Dart name';

  /// The `Can't rename a {runtimeType}` text, given its values.
  static String cantRenameARuntimeType(Object runtimeType) =>
      "Can't rename a $runtimeType";

  /// The `No declaration at {line}:{column} of {filePath}` text, given its values.
  static String noDeclarationAtLineColumnOf(
    int line,
    int column,
    String filePath,
  ) => 'No declaration at $line:$column of $filePath';
}
