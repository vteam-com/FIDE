import 'package:fcheck/fcheck.dart' as fcheck;
import 'package:fide/constants/app_strings.dart';
import 'package:path/path.dart' as p;

/// fCheck's widget state findings as the project's quality explains them:
/// the issue listing every `State` out of place, which Fix States fixes,
/// and the one listing, as errors, every test line reaching into a
/// `State`, which Fix States removes, explaining how to check the widget
/// instead.
extension WidgetStateIssues on fcheck.WidgetStateIssue {
  /// The kind of problem the `State`s' issue names.
  static const String title = QualityStrings.widgetStates;

  /// The kind of problem the tests' issue names.
  static const String testsTitle = QualityStrings.testsReachingIntoStates;

  /// What a stateful widget is, as every guidance about its `State`
  /// starts, before saying where the `State` belongs.
  static const String twoClasses = QualityStrings.aStatefulWidgetIsTwo;

  /// When a `State` stays public, following "stays" in every guidance
  /// about its `State`.
  static const String publicOnlyWhen = QualityStrings.publicOnlyWhenOtherFiles;

  /// Flutter's convention for a stateful widget's two classes, as
  /// Markdown, for the user and the AI.
  static const String guidance = QualityStrings.widgetStatesGuidance;

  /// Why a test reaching into a widget's `State` is wrong, how to check
  /// the widget instead, and what Fix States removes, as Markdown.
  static const String testsGuidance = QualityStrings.aWidgetsStateIsPrivate;

  /// Whether it is about a test reaching into the `State`, at the test's
  /// line, rather than about the `State` itself.
  bool get isInTest => type == fcheck.WidgetStateIssueType.reachedByTest;

  /// Whether Fix States fixes it, moving or renaming the `State` in its
  /// widget's library, or removing what a test does with it: not when the
  /// `State` is in another library than its widget.
  bool get isFixableByCode => isInWidgetLibrary;

  /// What is wrong and what to do, in one line.
  String get message => switch (type) {
    fcheck.WidgetStateIssueType.apart =>
      QualityStrings.stateBelongsBesideWidget(
        state,
        widget,
        p.basename(widgetFilePath),
      ),
    fcheck.WidgetStateIssueType.public =>
      QualityStrings.noOtherFileUsesStateMake(state, state),
    fcheck.WidgetStateIssueType.reachedByTest =>
      QualityStrings.testsStatePrivateToWidgetTest(state, widget, widget),
  };
}
