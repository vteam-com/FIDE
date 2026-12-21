part of 'unified_diff.dart';

/// One file's part of a unified diff: its path and lines.
class FileDiff {
  /// Starts the file whose diff [header] (`diff --git a/x b/y`) starts.
  FileDiff(String header)
    : path = header.substring(header.lastIndexOf(_newSide) + _newSide.length);

  /// What starts the path of the file's new side in a diff header.
  static const String _newSide = ' b/';

  /// What starts a line of a deleted file's diff header.
  static const String _deletedMode = 'deleted file mode';

  /// What starts a line of a new file's diff header.
  static const String _newMode = 'new file mode';

  /// What starts the lines naming the old and new sides of a file.
  static const List<String> _sideHeaders = ['--- ', '+++ '];

  /// What starts each part of a file's diff.
  static const String _hunkHeader = '@@';

  /// Whether the change deletes the file.
  bool isDeleted = false;

  /// Whether the change adds the file.
  bool isNew = false;

  /// The file's lines in the diff after its header.
  final List<DiffLine> lines = [];

  /// The project-relative path of the file.
  final String path;

  /// The run of changed lines the next line is part of, a line unchanged
  /// starting another.
  int _block = 0;

  /// Whether the lines read are past the header, in the first part or
  /// after, where a line removed may start as the side headers do.
  bool _inParts = false;

  /// Whether the lines read last were removed, so the lines added next
  /// replace them.
  bool _replacing = false;

  /// The type the next line of the file before the change is in; null at
  /// the top level.
  String? _oldScope;

  /// The type the next line of the file after the change is in; null at
  /// the top level.
  String? _newScope;

  /// The lines the change adds, but those another section tells.
  List<String> get added => [
    for (final line in lines)
      if (line.isAdded && !line.isTold) line.text,
  ];

  /// The lines the change adds that replace none it removes, but those
  /// another section tells.
  List<String> get addedAnew => [
    for (final line in lines)
      if (line.isAdded && line.isAnew && !line.isTold) line.text,
  ];

  /// The lines the change adds or removes, each with its `+` or `-`, but
  /// those another section tells.
  List<String> get changed => [
    for (final line in lines)
      if ((line.isAdded || line.isRemoved) && !line.isTold) line.signed,
  ];

  /// The path, saying when the change deletes or adds the file.
  String get label => isDeleted
      ? EditorStrings.pathDeleted(path)
      : isNew
      ? EditorStrings.pathNew(path)
      : path;

  /// Reads [line], the next line of the file's diff.
  void read(String line) {
    if (line.startsWith(_hunkHeader)) _inParts = true;
    if (!_inParts) {
      if (line.startsWith(_deletedMode)) isDeleted = true;
      if (line.startsWith(_newMode)) isNew = true;
      if (_sideHeaders.any(line.startsWith)) return;
    }
    final diffLine = DiffLine(line, block: _block, isAnew: !_replacing);
    if (line.startsWith(_hunkHeader)) {
      // Git ends the header with the line the part is in, as `class Foo {`
      _oldScope = _newScope = _scopeAfter(
        line
            .substring(line.lastIndexOf(_hunkHeader) + _hunkHeader.length)
            .trim(),
        null,
      );
    } else {
      if (!diffLine.isAdded) _oldScope = _scopeAfter(diffLine.text, _oldScope);
      if (!diffLine.isRemoved) {
        _newScope = _scopeAfter(diffLine.text, _newScope);
      }
    }
    diffLine.scope = diffLine.isRemoved ? _oldScope : _newScope;
    if (!diffLine.isAdded && !diffLine.isRemoved) _block++;
    if (!diffLine.isAdded) _replacing = diffLine.isRemoved;
    lines.add(diffLine);
  }

  /// The type the lines after [text] are in, [scope] the type [text] is
  /// in: a line starting at its start, but a comment, ends [scope], into
  /// the type it declares, if any.
  static String? _scopeAfter(String text, String? scope) {
    final code = text.trim();
    if (code.isEmpty || text.startsWith(' ') || text.startsWith('\t')) {
      return scope;
    }
    if (code.startsWith('//')) return scope;
    return DartDeclarationLine.type.firstMatch(code)?.group(1);
  }
}
