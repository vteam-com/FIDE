import 'package:fide/models/inspector_node.dart';
import 'package:fide/models/widget_details.dart';

/// A connection to the widget inspector of the app debugged: its widget
/// tree, a widget's details, and the widget picked, in FIDE or by a tap
/// in the app. Paths are absolute, lines 1-based.
abstract interface class WidgetInspector {
  /// Fires when the app's widgets may have changed: a hot reload or
  /// restart, a route pushed or popped.
  Stream<void> get changes;

  /// The id of each widget the user picks in the app, the one the
  /// project's code creates holding what was tapped.
  Stream<String> get selections;

  /// Whether the app's select mode is on, each time it changes there,
  /// such as from the app's own button leaving it.
  Stream<bool> get selectModes;

  /// The properties and layout of the widget [id]; null when the app no
  /// longer holds it.
  Future<WidgetDetails?> details(String id);

  /// Closes the connection, leaving the app running.
  Future<void> dispose();

  /// Picks the widget [id] in the app, which marks it while in select
  /// mode.
  Future<void> select(String id);

  /// Turns the app's select mode [on] or off.
  Future<void> setSelectMode({required bool on});

  /// The app's widgets that the project's code creates, under its root;
  /// null while the app shows none.
  Future<InspectorNode?> tree();
}
