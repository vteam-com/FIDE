part of 'repeated_settings_analyzer.dart';

/// Tells the types of a widget's settings for the [_CallCollector]: the
/// widgets, the layout ones never reported, and the styling settings,
/// compared across the project, from the content shown.
class _SettingTypes {
  const _SettingTypes._();

  /// Types of the settings naming what is shown rather than how.
  static const Set<String> choiceTypes = {'IconData'};

  /// Layout widgets, and their subclasses, never reported: repeating a
  /// layout is no concern.
  static const Set<String> _layoutWidgets = {
    'Align',
    'AspectRatio',
    'ConstrainedBox',
    'Flex',
    'Flexible',
    'FractionallySizedBox',
    'IndexedStack',
    'IntrinsicHeight',
    'IntrinsicWidth',
    'LimitedBox',
    'Padding',
    'Positioned',
    'ScrollView',
    'SingleChildScrollView',
    'SizedBox',
    'Spacer',
    'Stack',
    'Wrap',
  };

  /// Types a styling setting has, with their subclasses, besides numbers
  /// and enums.
  static const Set<String> _stylingTypes = {
    'AlignmentGeometry',
    'BorderRadiusGeometry',
    'BorderSide',
    'BoxBorder',
    'BoxConstraints',
    'BoxShadow',
    'ButtonStyle',
    'Color',
    'Curve',
    'Decoration',
    'Duration',
    'EdgeInsetsGeometry',
    'Gradient',
    'IconData',
    'InputDecoration',
    'Offset',
    'ShapeBorder',
    'Size',
    'StrutStyle',
    'TextStyle',
    'VisualDensity',
  };

  /// Numeric types a styling setting may have.
  static const Set<String> _numberTypes = {'double', 'int', 'num'};

  /// Whether [type] is a styling setting's: a number, an enum, or a
  /// [_stylingTypes] one.
  static bool isStyling(DartType type) {
    if (type is! InterfaceType) return false;
    final element = type.element;
    return _numberTypes.contains(element.name) ||
        element is EnumElement ||
        isA(type, _stylingTypes);
  }

  /// Whether [type] is a layout widget, or extends one.
  static bool isLayout(InterfaceType type) => isA(type, _layoutWidgets);

  /// Whether [type] is a widget, as [WidgetKinds] tells it.
  static bool isWidget(InterfaceType type) => WidgetKinds.isWidgetType(type);

  /// Whether [type] or a supertype of it is named in [names].
  static bool isA(InterfaceType type, Set<String> names) =>
      names.contains(type.element.name) ||
      type.allSupertypes.any(
        (supertype) => names.contains(supertype.element.name),
      );
}
