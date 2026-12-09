part of 'commit_digest.dart';

/// Finds in a diff's files the code moved unchanged and the declarations
/// renamed, marking their lines as told, so the digest says so once
/// instead of telling them removed and added.
class _ChangeMatcher {
  /// Matches the moves, then the renames, of [_files].
  _ChangeMatcher(this._files) {
    _matchMoves();
    _matchRenames();
  }

  /// Fewest lines with a letter a move between two places carries for the
  /// digest to tell it: fewer may be lines alike by chance, as `@override`.
  static const int _minMovedLines = 3;

  final List<FileDiff> _files;

  /// The lines moved unchanged, removed and added, by the files they moved
  /// from and to, the same file for code moved within it.
  final Map<({FileDiff from, FileDiff to}), List<DiffLine>> moves = {};

  /// The declarations renamed, by their old and new names.
  final Set<({String from, String to})> renames = {};

  /// Whether a reported move joins [from] and [to], or they are one file.
  bool _connected(FileDiff from, FileDiff to) =>
      from == to ||
      moves.keys.any((move) => move.from == from && move.to == to);

  /// Marks the lines removed in one place and added unchanged, but for
  /// their indentation, in another as moved, so no section tells them as
  /// removed and added: those added back in their own run of changes are
  /// only indented anew, and a move between two places carrying fewer
  /// than [_minMovedLines] lines with a letter is left as changes, its
  /// lines alike by chance.
  void _matchMoves() {
    final removed = <String, List<({FileDiff file, DiffLine line})>>{};
    for (final file in _files) {
      for (final line in file.lines) {
        if (line.isRemoved && line.code.isNotEmpty) {
          (removed[line.code] ??= []).add((file: file, line: line));
        }
      }
    }
    for (final file in _files) {
      // Where the last line came from, so a block moves together
      FileDiff? from;
      for (final line in file.lines) {
        final twins = line.isAdded ? removed[line.code] : null;
        if (twins == null || twins.isEmpty) continue;
        final twin = twins.removeAt(
          max(0, twins.indexWhere((twin) => twin.file == from)),
        );
        from = twin.file;
        twin.line.isTold = line.isTold = true;
        if (twin.file == file && twin.line.block == line.block) continue;
        line
          ..movedFrom = twin.file
          ..twin = twin.line;
        (moves[(from: twin.file, to: file)] ??= [])
          ..add(twin.line)
          ..add(line);
      }
    }
    moves.removeWhere((_, lines) {
      final isChance =
          lines.where((line) => line.isAdded && line.hasLetter).length <
          _minMovedLines;
      if (isChance) {
        for (final line in lines) {
          line
            ..isTold = false
            ..movedFrom = null
            ..twin = null;
        }
      }
      return isChance;
    });
  }

  /// Marks a declaration removed and one added in its place, under
  /// another name but for which their lines are alike, as renamed: in one
  /// file, or two a move joins.
  void _matchRenames() {
    final removed =
        <String, List<({FileDiff file, DiffLine line, String name})>>{};
    for (final file in _files) {
      for (final line in file.lines) {
        if (line.isRemoved && !line.isTold) {
          if (DartDeclarationLine.renamable(line.code) case final name?) {
            (removed[DartDeclarationLine.unnamed(line.code, name)] ??= []).add((
              file: file,
              line: line,
              name: name,
            ));
          }
        }
      }
    }
    for (final file in _files) {
      for (final line in file.lines) {
        if (!line.isAdded || line.isTold) continue;
        final name = DartDeclarationLine.renamable(line.code);
        final twins = name == null
            ? null
            : removed[DartDeclarationLine.unnamed(line.code, name)];
        final at = twins?.indexWhere((twin) => _connected(twin.file, file));
        if (twins == null || at == null || at == -1) continue;
        final twin = twins.removeAt(at);
        twin.line.isTold = line.isTold = true;
        renames.add((from: twin.name, to: name!));
      }
    }
  }
}
