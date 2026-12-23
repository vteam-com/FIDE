// ignore: fcheck_hardcoded_strings

part of 'app_strings.dart';

/// Text of the Analyzer tab's reviews: File Layout, Repeated Widget Settings
/// and Dialogs in Views.
class AnalyzerStrings {
  AnalyzerStrings._();

  /// The `Extract Dialog` text.
  static const String extractDialog = 'Extract Dialog';

  /// The `Move All` text.
  static const String moveAll = 'Move All';

  /// The `Built alike except for one setting: pick the right value and remove the difference.` text.
  static const String driftedSettings =
      'Built alike except for one setting: pick the right value and remove the difference.';

  /// The `Built with the same settings in several files: one shared widget should build it.` text.
  static const String sameSettings =
      'Built with the same settings in several files: one shared widget should build it.';

  /// The `Decide which value is right, then make every place use it and share it (a shared widget or a design token) so they no longer differ; keep what each place must show.` text.
  static const String aiFixDrift =
      'Decide which value is right, then make every place use it and share it (a shared widget or a design token) so they no longer differ; keep what each place must show.';

  /// The `Every use passes the same value: make it the default, in the widget, a helper or the theme.` text.
  static const String sameValueEverywhere =
      'Every use passes the same value: make it the default, in the widget, a helper or the theme.';

  /// The `Extract one shared widget under lib/widgets/ building it with these settings, and use it in every place.` text.
  static const String aiExtractSharedWidget =
      'Extract one shared widget under lib/widgets/ building it with these settings, and use it in every place.';

  /// The `Make this value the default, in the widget for a project widget or in the app theme for a Flutter one, and remove it from every place.` text.
  static const String aiMakeDefault =
      'Make this value the default, in the widget for a project widget or in the app theme for a Flutter one, and remove it from every place.';

  /// The `No automatic fix: its code can't move to a shared widget as written (a private name, a generic type, a default the widget would change, or a slot taking only this widget, such as an appBar).` text.
  static const String sameSettingsNoFix =
      'No automatic fix: its code can\'t move to a shared widget as written (a private name, a generic type, a default the widget would change, or a slot taking only this widget, such as an appBar).';

  /// File Layout's loading message.
  static const String placingFilesOfLib = 'Placing the files of lib…';

  /// Repeated Widget Settings' loading message.
  static const String comparingWidgetsOfLib = 'Comparing the widgets of lib…';

  /// Dialogs in Views' loading message.
  static const String readingViewsOfLib = 'Reading the views of lib…';

  /// The `Fixed {places}` text, given its values.
  static String fixedPlaces(String places) => 'Fixed $places';

  /// The `move the files` text.
  static const String moveTheFiles = 'move the files';

  /// The `Moved {files}` text, given its values.
  static String movedFiles(String files) => 'Moved $files';

  /// The `split the file` text.
  static const String splitTheFile = 'split the file';

  /// The `{findings} with no change offered` text, given its values.
  static String findingsWithNoChangeOffered(String findings) =>
      '$findings with no change offered';

  /// The `Extract` text.
  static const String extract = 'Extract';

  /// The `Moving it would add a Layers issue: {issue}` text, given its values.
  static String movingItWouldAddALayers(String issue) =>
      'Moving it would add a Layers issue: $issue';

  /// The `From {movePath} to {target}{value}` text, given its values.
  static String fromMovePathToTargetValue(
    String movePath,
    String target,
    String value,
  ) => 'From $movePath to $target$value';

  /// The `Moves along, so no Layers issue is added: {along}` text, given its values.
  static String movesAlongSoNoLayersIssue(String along) =>
      'Moves along, so no Layers issue is added: $along';

  /// The `Fixes a Layers issue: {issue}` text, given its values.
  static String fixesALayersIssueIssue(String issue) =>
      'Fixes a Layers issue: $issue';

  /// The `{files} FIDE can't move` text, given its values.
  static String filesFideCantMove(String files) => "$files FIDE can't move";

  /// The `Every file is in its folder` text.
  static const String everyFileIsInIts = 'Every file is in its folder';

  /// The `Dialog name` text.
  static const String dialogName = 'Dialog name';

  /// The `{dialogs} FIDE can't extract` text, given its values.
  static String dialogsFideCantExtract(String dialogs) =>
      "$dialogs FIDE can't extract";

  /// The `No view builds a dialog` text.
  static const String noViewBuildsADialog = 'No view builds a dialog';

  /// The `{places} in {files}{value}` text, given its values.
  static String placesInFilesValue(String places, String files, String value) =>
      '$places in $files$value';

  /// The `In a view` text.
  static const String inAView = 'In a view';

  /// The `In a widget` text.
  static const String inAWidget = 'In a widget';

  /// The `No repeated widget settings found` text.
  static const String noRepeatedWidgetSettingsFound =
      'No repeated widget settings found';

  /// The `Extract Widget` text.
  static const String extractWidget = 'Extract Widget';

  /// The `Widget name` text.
  static const String widgetName = 'Widget name';

  /// The review's Markdown heading, `# Repeated Widget Settings`.
  static const String repeatedWidgetSettingsHeading =
      '# $repeatedWidgetSettings';

  /// The `builds {widget}` text, given its values.
  static String buildsWidget(String widget) => 'builds $widget';

  /// The `in {name}` text, given its values.
  static String inName(String name) => 'in $name';

  /// The `Screens and pages, widgets building a Scaffold or opened…` text, given its values.
  static String screensAndPagesWidgetsBuildingA(String targetOf) =>
      'Screens and pages, widgets building a Scaffold or opened as a '
      'route, belong in $targetOf.';

  /// The `Widgets reading no app state, even through what they impo…` text, given its values.
  static String widgetsReadingNoAppStateEven(String targetOf) =>
      'Widgets reading no app state, even through what they import, '
      'belong in $targetOf.';

  /// The `Plain Dart types, without Flutter, I/O or async code, bel…` text, given its values.
  static String plainDartTypesWithoutFlutterI(String targetOf) =>
      'Plain Dart types, without Flutter, I/O or async code, belong in '
      '$targetOf.';

  /// The review's Markdown heading, `# File Layout`.
  static const String fileLayoutHeading = '# $fileLayout';

  /// The `{files} to move, of {fileCount}` text, given its values.
  static String filesToMoveOfFileCount(String files, int fileCount) =>
      '$files to move, of $fileCount';

  /// The `A dialog built inside a view belongs in its own widget in…` text, given its values.
  static String aDialogBuiltInsideAView(String first) =>
      'A dialog built inside a view belongs in its own widget in $first'
      ', so the view only opens it.';

  /// The review's Markdown heading, `# Dialogs in Views`.
  static const String dialogsInViewsHeading = '# $dialogsInViews';

  /// The `{dialogs} built in {views}` text, given its values.
  static String dialogsBuiltInViews(String dialogs, String views) =>
      '$dialogs built in $views';

  /// The `Number {widget}` text, given its values.
  static String numberWidget(String widget) => 'Number $widget';

  /// The `argument {value}` text, given its values.
  static String argumentValue(int value) => 'argument $value';

  /// The `File Layout` text.
  static const String fileLayout = 'File Layout';

  /// The `Repeated Widget Settings` text.
  static const String repeatedWidgetSettings = 'Repeated Widget Settings';

  /// The `Dialogs in Views` text.
  static const String dialogsInViews = 'Dialogs in Views';

  /// The `Same settings` text.
  static const String sameSettingsLabel = 'Same settings';

  /// The `Drifted copies` text.
  static const String driftedCopies = 'Drifted copies';

  /// The `No automatic fix: which value is right is yours to choose.` text.
  static const String noAutomaticFixWhichValue =
      'No automatic fix: which value is right is yours to choose.';

  /// The `Same value everywhere` text.
  static const String sameValueEverywhereLabel = 'Same value everywhere';

  /// The `No automatic fix yet: do as suggested.` text.
  static const String noAutomaticFixYetDo =
      'No automatic fix yet: do as suggested.';

  /// The `Numbers matching a constant` text.
  static const String numbersMatchingAConstant = 'Numbers matching a constant';

  /// The `A number written where a constant of the project has that…` text.
  static const String aNumberWrittenWhereA =
      'A number written where a constant of the project has that value.';

  /// The `No automatic fix: no constant names this setting.` text.
  static const String noAutomaticFixNoConstant =
      'No automatic fix: no constant names this setting.';

  /// The `Use {name}` text, given its values.
  static String useName(String name) => 'Use $name';

  /// The `Extracted {widgetName}` text, given its values.
  static String extractedWidgetName(String widgetName) =>
      'Extracted $widgetName';

  /// The `{target} already exists` text, given its values.
  static String targetAlreadyExists(String target) => '$target already exists';

  /// The `{value} files would move to {target}` text, given its values.
  static String valueFilesWouldMoveToTarget(int? value, String target) =>
      '$value files would move to $target';

  /// The `No automatic fix: the view doesn't see Flutter's widgets.` text.
  static const String noAutomaticFixTheView =
      "No automatic fix: the view doesn't see Flutter's widgets.";

  /// The `No automatic fix: no import of the view names {topName} a…` text, given its values.
  static String noAutomaticFixNoImportOf(String? topName) =>
      'No automatic fix: no import of the view names $topName as the '
      'dialog does.';

  /// The `, which adds its {wrappers}` text, given its values.
  static String whichAddsItsWrappers(String wrappers) =>
      ', which adds its $wrappers';

  /// The `Extract Widget…` fix, asking the new widget's name first.
  static const String extractWidgetEllipsis = '$extractWidget…';

  /// The `Set it once in the app theme` text.
  static const String setItOnceInThe = 'Set it once in the app theme';

  /// The `Extract a shared widget setting it, as {widget} has no theme` text, given its values.
  static String extractASharedWidgetSettingIt(String widget) =>
      'Extract a shared widget setting it, as $widget has no theme';

  /// The `Extract a shared widget` text.
  static const String extractASharedWidget = 'Extract a shared widget';

  /// The `Use {className} ({path}){addition}` text, given its values.
  static String useClassNamePathAddition(
    String? className,
    String path,
    String addition,
  ) => 'Use $className ($path)$addition';

  /// The `Call {helperName}() ({path}), which builds it` text, given its values.
  static String callHelperNamePathWhichBuildsIt(
    String helperName,
    String path,
  ) => 'Call $helperName() ($path), which builds it';

  /// The `No automatic fix: it names the type parameter {nodeName}.` text, given its values.
  static String noAutomaticFixItNamesThe(Object nodeName) =>
      'No automatic fix: it names the type parameter $nodeName.';

  /// The `No automatic fix: it reads the builder's {nodeName}.` text, given its values.
  static String noFixReadsBuilderMember(String nodeName) =>
      "No automatic fix: it reads the builder's $nodeName.";

  /// The `No automatic fix: it calls the view's super class.` text.
  static const String noAutomaticFixItCalls =
      "No automatic fix: it calls the view's super class.";

  /// The `No automatic fix: it passes the view on.` text.
  static const String noFixPassesView =
      'No automatic fix: it passes the view on.';

  /// The `No automatic fix: it uses {name}, private to the view.` text, given its values.
  static String noFixUsesViewPrivate(String name) =>
      'No automatic fix: it uses $name, private to the view.';

  /// The `No automatic fix: it uses {name}, declared in the view.` text, given its values.
  static String noFixUsesViewDeclaration(String name) =>
      'No automatic fix: it uses $name, declared in the view.';

  /// The `No automatic fix: the type of {argument}, {type}, can't b…` text, given its values.
  static String noAutomaticFixTheTypeOf(String argument, String type) =>
      "No automatic fix: the type of $argument, $type, can't be named "
      "in its own file.";

  /// The `No automatic fix: {argument} and {argument2} would share…` text, given its values.
  static String noFixArgumentsShareName(
    String argument,
    String argument2,
    String field,
  ) =>
      'No automatic fix: $argument and $argument2 would share the name '
      '$field.';

  /// The `No automatic fix: it reads the view's {nodeName}.` text, given its values.
  static String noFixReadsViewMember(String nodeName) =>
      "No automatic fix: it reads the view's $nodeName.";

  /// The `No automatic fix: it calls the generic method {nodeName}.` text, given its values.
  static String noAutomaticFixItCallsThe(String nodeName) =>
      'No automatic fix: it calls the generic method $nodeName.';

  /// The `No automatic fix: it passes the view's widget on.` text.
  static const String noFixPassesViewWidget =
      "No automatic fix: it passes the view's widget on.";

  /// The `, with {parts}` text, given its values.
  static String withParts(String parts) => ', with $parts';

  /// The `Repeated widget settings "{title}" ({kindLabel}): {widget…` text, given its values.
  static String repeatedWidgetSettingsRequest(
    String title,
    String kindLabel,
    String widget,
    String value,
    String places,
    String files,
  ) =>
      'Repeated widget settings "$title" ($kindLabel): $widget is '
      'built $value in $places of $files, written as:';

  /// The `No automatic fix: it calls widget.{methodNameName}.` text, given its values.
  static String noAutomaticFixItCallsWidget(String methodNameName) =>
      'No automatic fix: it calls widget.$methodNameName.';

  /// The `{path} already exists: pick another name` text, given its values.
  static String pathAlreadyExistsPickAnotherName(String path) =>
      '$path already exists: pick another name';

  /// The `Not fixed: it would add a Layers issue fCheck reports: {m…` text, given its values.
  static String notFixedItWouldAddA(String message) =>
      'Not fixed: it would add a Layers issue fCheck reports: $message';

  /// The `Rewriting {files}…` text, given its values.
  static String rewritingFiles(String files) => 'Rewriting $files…';

  /// The `Moving {files} and pointing every import at {movesCount}…` text, given its values.
  static String movingFilesAndPointingEveryImport(
    String files,
    String movesCount,
  ) => 'Moving $files and pointing every import at $movesCount…';

  /// The `No automatic fix: its builder is not written in place.` text.
  static const String noFixBuilderNotInPlace =
      'No automatic fix: its builder is not written in place.';

  /// The `No automatic fix: its builder runs code before returning…` text.
  static const String noFixBuilderRunsCode =
      'No automatic fix: its builder runs code before returning the '
      'dialog.';

  /// The `No automatic fix: the project has no package name.` text.
  static const String noAutomaticFixTheProject =
      'No automatic fix: the project has no package name.';

  /// The `No automatic fix: no place maps onto the helper's paramet…` text.
  static const String noAutomaticFixNoPlace =
      "No automatic fix: no place maps onto the helper's parameters.";

  /// The `No automatic fix: it changes the view's state.` text.
  static const String noAutomaticFixItChanges =
      "No automatic fix: it changes the view's state.";
}
