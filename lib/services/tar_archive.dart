import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

/// Reads files out of a tar archive held in memory, in the ustar layout
/// pub.dev's package archives use: text in, bytes out, with no disk
/// access.
abstract final class TarArchive {
  /// Size of a header, and the unit a file's content is padded to.
  static const int _blockSize = 512;

  /// Where a header's file name is, and its length.
  static const int _nameOffset = 0;
  static const int _nameLength = 100;

  /// Where a header's content size is, in octal, and its length.
  static const int _sizeOffset = 124;
  static const int _sizeLength = 12;
  static const int _octal = 8;

  /// Where a header's entry type is.
  static const int _typeOffset = 156;

  /// Where a ustar header's path prefix is, and its length.
  static const int _prefixOffset = 345;
  static const int _prefixLength = 155;

  /// Entry types of a regular file: `'0'`, or NUL in old archives.
  static const Set<int> _fileTypes = {0x30, 0};

  /// What some archives put before each path.
  static const String _currentFolder = './';

  /// The content of the first regular file in [archive] whose path, as
  /// `lib/a.dart` without a leading `./`, [matches] accepts; null when
  /// none does.
  static Uint8List? file(
    Uint8List archive,
    bool Function(String path) matches,
  ) {
    var offset = 0;
    while (offset + _blockSize <= archive.length) {
      final header = Uint8List.sublistView(
        archive,
        offset,
        offset + _blockSize,
      );
      // The archive ends with blocks of zeros
      if (header.every((byte) => byte == 0)) return null;
      final name = _field(header, _nameOffset, _nameLength);
      final prefix = _field(header, _prefixOffset, _prefixLength);
      final size =
          int.tryParse(
            _field(header, _sizeOffset, _sizeLength).trim(),
            radix: _octal,
          ) ??
          0;
      var path = prefix.isEmpty ? name : '$prefix/$name';
      if (path.startsWith(_currentFolder)) {
        path = path.substring(_currentFolder.length);
      }
      final start = offset + _blockSize;
      if (_fileTypes.contains(header[_typeOffset]) && matches(path)) {
        return Uint8List.sublistView(
          archive,
          start,
          min(start + size, archive.length),
        );
      }
      final blocks = (size + _blockSize - 1) ~/ _blockSize;
      offset = start + blocks * _blockSize;
    }
    return null;
  }

  /// The text of a header field: its [length] bytes from [start], up to
  /// the first NUL.
  static String _field(Uint8List header, int start, int length) {
    var end = start;
    while (end < start + length && header[end] != 0) {
      end++;
    }
    return utf8.decode(
      Uint8List.sublistView(header, start, end),
      allowMalformed: true,
    );
  }
}
