import 'package:fide/models/source_location.dart';

/// The lines the debugger pauses at, by file: an immutable value, each
/// change making a new one, kept per project.
class Breakpoints {
  /// Creates the breakpoints of [_lines]: 1-based lines by absolute path.
  const Breakpoints([this._lines = const {}]);

  /// Reads the breakpoints [toJson] wrote.
  factory Breakpoints.fromJson(Object? json) => Breakpoints({
    for (final MapEntry(:key, :value) in (json as Map<String, dynamic>).entries)
      key: {...(value as List<dynamic>).cast<int>()},
  });

  final Map<String, Set<int>> _lines;

  /// Every breakpoint, by file then line.
  List<SourceLocation> get all => [
    for (final path in _lines.keys.toList()..sort())
      for (final line in _lines[path]!.toList()..sort())
        SourceLocation(path, line),
  ];

  /// How many breakpoints there are.
  int get count => _lines.values.fold(0, (sum, lines) => sum + lines.length);

  /// Whether there is none.
  bool get isEmpty => _lines.isEmpty;

  /// The files holding breakpoints.
  Iterable<String> get paths => _lines.keys;

  /// The 1-based lines of the file at [path] holding a breakpoint.
  Set<int> linesOf(String path) => _lines[path] ?? const {};

  /// The breakpoints as JSON, which [Breakpoints.fromJson] reads back.
  Map<String, List<int>> toJson() => {
    for (final MapEntry(:key, :value) in _lines.entries)
      key: value.toList()..sort(),
  };

  /// These breakpoints with one at [line] of [path] added, or removed
  /// when there is one.
  Breakpoints toggled(String path, int line) {
    final lines = linesOf(path);
    return lines.contains(line)
        ? without(path, line)
        : Breakpoints({
            ..._lines,
            path: {...lines, line},
          });
  }

  /// These breakpoints without the one at [line] of [path].
  Breakpoints without(String path, int line) {
    final lines = {...linesOf(path)}..remove(line);
    return Breakpoints({
      for (final MapEntry(:key, :value) in _lines.entries)
        if (key != path) key: value,
      if (lines.isNotEmpty) path: lines,
    });
  }
}
