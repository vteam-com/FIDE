part of 'palette_entry.dart';

/// A project file the palette opens.
class PaletteFile extends PaletteEntry {
  /// Creates the entry of the file at [path].
  const PaletteFile(this.path);

  /// The file's absolute path.
  final String path;
}
