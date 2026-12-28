import 'package:fide/models/palette_entry.dart';
import 'package:fide/models/quick_open_matcher.dart';

/// What the Go to File palette finds: the project's files, ranked by
/// [QuickOpenMatcher], and the commands, each word typed starting one of
/// its name's, so a file's name rarely finds one by chance.
class PaletteSearch {
  /// Creates the search of [files], of the project at [rootPath], and
  /// [commands], each list in the order shown before anything is typed.
  PaletteSearch({
    required List<String> files,
    required String rootPath,
    required this.commands,
  }) : _files = QuickOpenMatcher(files, rootPath: rootPath);

  /// What parts the words of a command's name and of a query.
  static final RegExp _separators = RegExp(r'[\s/&]+');

  /// The commands found.
  final List<PaletteCommand> commands;

  /// Ranks the files.
  final QuickOpenMatcher _files;

  /// The entries matching [query], at most [limit].
  ///
  /// The file whose name starts with the query stays first, so typing a
  /// file's name and Enter opens it; the commands follow, then the other
  /// files. Before anything is typed, the files, then the commands.
  List<PaletteEntry> find(String query, {required int limit}) {
    final typed = query.trim();
    final files = [
      for (final path in _files.rankFor(typed, limit: limit)) PaletteFile(path),
    ];
    final found = _commandsFor(typed);
    if (typed.isEmpty) return [...files, ...found].take(limit).toList();
    final leading =
        files.isNotEmpty && QuickOpenMatcher.startsName(files.first.path, typed)
        ? 1
        : 0;
    return [
      ...files.take(leading),
      ...found,
      ...files.skip(leading),
    ].take(limit).toList();
  }

  /// The commands each word of [query] starts a word of, those whose name
  /// starts with it first; every command for an empty one.
  List<PaletteCommand> _commandsFor(String query) {
    final words = _wordsOf(query);
    final matching = [
      for (final command in commands)
        if (_wordsOf(command.label) case final names
            when words.every(
              (word) => names.any((name) => name.startsWith(word)),
            ))
          (
            command,
            leads: words.isEmpty || names.first.startsWith(words.first),
          ),
    ];
    return [
      for (final (command, :leads) in matching)
        if (leads) command,
      for (final (command, :leads) in matching)
        if (!leads) command,
    ];
  }

  /// The words of [text], lowercase.
  static List<String> _wordsOf(String text) => [
    for (final word in text.toLowerCase().split(_separators))
      if (word.isNotEmpty) word,
  ];
}
