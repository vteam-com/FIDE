import 'dart:io';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/services/file_content_reader.dart';
import 'package:fide/services/file_entry_service.dart';
import 'package:flutter/services.dart';

/// Registers font files with the engine so text can be drawn in them,
/// each version of a file once, under a family name of its own.
///
/// Keeps the families it registered, so one loader is shared by the app
/// (`fontFileLoaderProvider`); reads files through the injected
/// [FileContentReader] and [FileEntryService].
class FontFileLoader {
  /// Bytes of a font file's signature, at its start.
  static const int _signatureLength = 4;

  /// Signatures of the font files the engine draws: TrueType (two forms),
  /// OpenType with PostScript outlines, and TrueType collections.
  static const List<List<int>> _signatures = [
    [0x00, 0x01, 0x00, 0x00],
    [0x74, 0x72, 0x75, 0x65], // 'true'
    [0x4F, 0x54, 0x54, 0x4F], // 'OTTO'
    [0x74, 0x74, 0x63, 0x66], // 'ttcf'
  ];

  /// Families registered or registering, by family name.
  final Map<String, Future<String>> _families = {};

  final FileContentReader _reader;

  final FileEntryService _entries;

  /// Creates a loader reading font files with [reader] and their
  /// modification time with [entries].
  FontFileLoader({required this._reader, required this._entries});

  /// Whether [bytes] start like a TrueType or OpenType font file.
  static bool isFontData(Uint8List bytes) {
    if (bytes.length < _signatureLength) return false;
    return _signatures.any(
      (signature) =>
          Iterable<int>.generate(_signatureLength)
              .every((index) => bytes[index] == signature[index]),
    );
  }

  /// Registers the font file at [filePath] and returns the family to draw
  /// text in it; a file changed on disk since is registered anew.
  ///
  /// Throws a [FormatException] when the file isn't a TrueType or OpenType
  /// font, and a [FileSystemException] when it can't be read.
  Future<String> load(String filePath) async {
    final stamp = await _entries.stamp(filePath);
    if (stamp == null) {
      throw FileSystemException(EditorStrings.noSuchFontFile, filePath);
    }
    final family =
        'fide-font:$filePath@${stamp.modified.microsecondsSinceEpoch}';
    final loading = _families.putIfAbsent(
      family,
      () => _register(filePath, family),
    );
    try {
      return await loading;
    } catch (_) {
      // Try again next time, once the file may be fixed
      _families.remove(family);
      rethrow;
    }
  }

  /// Reads the file at [filePath] and registers it as [family].
  Future<String> _register(String filePath, String family) async {
    final bytes = await _reader.readBytes(filePath);
    if (!isFontData(bytes)) {
      throw const FormatException(EditorStrings.notATrueTypeOrOpenType);
    }
    final loader = FontLoader(family)
      ..addFont(Future.value(ByteData.sublistView(bytes)));
    await loader.load();
    return family;
  }
}
