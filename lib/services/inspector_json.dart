import 'package:fide/constants/data_keys.dart';
import 'package:fide/models/inspector_node.dart';
import 'package:fide/models/inspector_property.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/models/widget_details.dart';

/// Reads what Flutter's widget inspector answers: its JSON diagnostics
/// nodes, as `ext.flutter.inspector.*` returns them.
abstract final class InspectorJson {
  static const String _children = 'children';
  static const String _column = 'column';
  static const String _constraints = 'constraints';
  static const String _creationLocation = 'creationLocation';
  static const String _description = 'description';
  static const String _file = 'file';
  static const String _flexFactor = 'flexFactor';
  static const String _flexFit = 'flexFit';
  static const String _height = 'height';

  /// The levels of the properties left out: those hidden, and those at
  /// their default value, as DevTools leaves them out.
  static const Set<String> _quietLevels = {'hidden', 'fine'};
  static const String _level = 'level';
  static const String _line = 'line';
  static const String _properties = 'properties';
  static const String _size = 'size';
  static const String _textPreview = 'textPreview';
  static const String _valueId = 'valueId';
  static const String _widgetRuntimeType = 'widgetRuntimeType';
  static const String _width = 'width';

  /// The details of the widget [id]: its properties from the details
  /// subtree [details], its layout from the layout explorer's node
  /// [layout].
  static WidgetDetails details(String id, Object? details, Object? layout) {
    final layoutMap = _map(layout);
    final size = _map(layoutMap?[_size]);
    return WidgetDetails(
      id: id,
      properties: [
        for (final property in _list(_map(details)?[_properties]))
          if (_map(property) case final map?)
            if (map[DataKeys.name] case final String name)
              if (!_quietLevels.contains(map[_level]))
                InspectorProperty(name, '${map[_description] ?? ''}'),
      ],
      width: _number(size?[_width]),
      height: _number(size?[_height]),
      constraints: _map(layoutMap?[_constraints])?[_description] as String?,
      flexFactor: layoutMap?[_flexFactor] as int?,
      flexFit: layoutMap?[_flexFit] as String?,
    );
  }

  /// The widget the node [json] describes, with those under it; null when
  /// it is no widget node.
  ///
  /// The app gives the text a paragraph draws to every widget down to it,
  /// such as an `Expanded` holding a `Text`: only the lowest keeps it.
  static InspectorNode? node(Object? json) {
    final map = _map(json);
    final id = map?[_valueId];
    if (map == null || id is! String) return null;
    final children = [for (final child in _list(map[_children])) ?node(child)];
    final text = map[_textPreview] as String?;
    return InspectorNode(
      id: id,
      type: '${map[_widgetRuntimeType] ?? map[_description] ?? ''}',
      location: _location(map[_creationLocation]),
      text: children.any((child) => child.text == text) ? null : text,
      children: children,
    );
  }

  /// [json] as a list; empty when it is none.
  static List<Object?> _list(Object? json) =>
      json is List<Object?> ? json : const [];

  /// The place in a project file the creation location [json] names;
  /// null when it is none or not in a file.
  static SourceLocation? _location(Object? json) {
    final map = _map(json);
    final uri = Uri.tryParse('${map?[_file]}');
    final line = map?[_line];
    if (uri == null || uri.scheme != DataKeys.fileScheme || line is! int) {
      return null;
    }
    final column = map?[_column];
    return SourceLocation(
      uri.toFilePath(),
      line,
      column: column is int ? column : 1,
    );
  }

  /// [json] as a map; null when it is none.
  static Map<String, Object?>? _map(Object? json) =>
      json is Map<String, Object?> ? json : null;

  /// The number [json] writes, as the inspector writes sizes; null when
  /// it is none.
  static double? _number(Object? json) => switch (json) {
    final num number => number.toDouble(),
    final String text => double.tryParse(text),
    _ => null,
  };
}
