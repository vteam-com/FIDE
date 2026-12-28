import 'package:fide/constants/data_keys.dart';
import 'package:fide/models/app_frame.dart';
import 'package:fide/models/rebuilt_widget.dart';
import 'package:fide/models/source_location.dart';

/// The widgets each place of the code creates, by the app's id of the
/// place, none counted yet.
typedef WidgetPlaces = Map<int, RebuiltWidget>;

/// Reads what an app tells of its frames: the data of Flutter's
/// `Flutter.Frame` and `Flutter.RebuiltWidgets` events.
abstract final class PerformanceJson {
  static const String _build = 'build';
  static const String _columns = 'columns';
  static const String _events = 'events';
  static const String _frameNumber = 'frameNumber';
  static const String _ids = 'ids';
  static const String _lines = 'lines';
  static const String _locations = 'locations';
  static const String _names = 'names';
  static const String _number = 'number';
  static const String _raster = 'raster';

  /// How many numbers tell each place rebuilt: its id, then its count.
  static const int _eventSize = 2;

  /// The frame the `Flutter.Frame` event of [data] tells; null when it
  /// isn't one.
  static AppFrame? frame(Map<String, Object?> data) => switch (data) {
    {
      _number: final int number,
      _build: final int build,
      _raster: final int raster,
    } =>
      AppFrame(
        number: number,
        build: Duration(microseconds: build),
        raster: Duration(microseconds: raster),
      ),
    _ => null,
  };

  /// The number of the frame the `Flutter.RebuiltWidgets` event of [data]
  /// is about; null when it isn't one.
  static int? frameNumberOf(Map<String, Object?> data) =>
      data[_frameNumber] as int?;

  /// The places the `Flutter.RebuiltWidgets` event of [data] names, those
  /// the app never named before.
  static WidgetPlaces newPlaces(Map<String, Object?> data) =>
      places(data[_locations]);

  /// The places [json] names, as the app maps them: by file, its places'
  /// ids, lines, columns and widgets; those in no file left out.
  static WidgetPlaces places(Object? json) => {
    if (json is Map<String, Object?>)
      for (final MapEntry(key: file, value: places) in json.entries)
        if (places case {
          _ids: final List<Object?> ids,
          _lines: final List<Object?> lines,
          _columns: final List<Object?> columns,
          _names: final List<Object?> names,
        })
          if (Uri.tryParse(file) case final uri?
              when uri.isScheme(DataKeys.fileScheme))
            for (final (index, id) in ids.indexed)
              if ((id, lines[index], columns[index]) case (
                final int id,
                final int line,
                final int column,
              ))
                id: RebuiltWidget(
                  name: '${names[index] ?? ''}',
                  location: SourceLocation(
                    uri.toFilePath(),
                    line,
                    column: column,
                  ),
                  count: 0,
                ),
  };

  /// The widgets the `Flutter.RebuiltWidgets` event of [data] counts, each
  /// at its place in [places], one of an unknown place left out.
  static List<RebuiltWidget> rebuilt(
    Map<String, Object?> data,
    WidgetPlaces places,
  ) {
    final events = data[_events];
    if (events is! List<Object?>) return const [];
    return [
      for (var i = 0; i + 1 < events.length; i += _eventSize)
        if ((places[events[i]], events[i + 1]) case (
          final place?,
          final int count,
        ))
          RebuiltWidget(
            name: place.name,
            location: place.location,
            count: count,
          ),
    ];
  }
}
