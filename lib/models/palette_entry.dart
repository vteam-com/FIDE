import 'package:fide/models/menu_items.dart';
import 'package:fide/models/shortcut_help_entry.dart';
import 'package:flutter/widgets.dart';

part 'palette_entry.palette_command.dart';
part 'palette_entry.palette_file.dart';

/// One result of the Go to File palette: a file to open
/// ([PaletteFile]) or a command to run ([PaletteCommand]).
sealed class PaletteEntry {
  /// Creates the entry.
  const PaletteEntry();
}
