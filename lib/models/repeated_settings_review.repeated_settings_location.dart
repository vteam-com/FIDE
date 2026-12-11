part of 'repeated_settings_review.dart';

/// Where a widget is built: a [location] in a view or in a widget.
class RepeatedSettingsLocation {
  /// Creates the location at [location], inside [className], in a view
  /// when [isInView].
  const RepeatedSettingsLocation(
    this.location, {
    this.className,
    this.isInView = false,
  });

  /// The class the widget is built in, the widget for a widget's `State`,
  /// which is part of it; null outside a class.
  final String? className;

  /// Whether the widget is built in a view, a file declaring a screen as
  /// the File Layout review judges it, wherever it is; else in a widget.
  final bool isInView;

  /// The file's project-relative path and the 1-based line.
  final SourceLocation location;

  /// Whether the location is in a shared widget, under `lib/widgets/`.
  bool get isSharedWidget => location.path.startsWith(sharedWidgetsFolder);

  /// Folder of the project's shared widgets.
  static const String sharedWidgetsFolder = 'lib/widgets/';

  @override
  String toString() => '$location';
}
