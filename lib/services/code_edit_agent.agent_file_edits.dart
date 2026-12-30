part of 'code_edit_agent.dart';

/// A file the model edited: what it held [before] the first edit, null
/// when it was none, and [after] the last.
typedef _EditedFile = ({Uint8List? before, Uint8List? after});

/// What the agent's tools change of the project's files, each answering
/// with what the model would otherwise read the file again for.
class AgentFileEdits {
  /// Creates the edits of the files [_read] reads.
  AgentFileEdits(this._read);

  final AgentFileTools _read;

  /// The files edited, by absolute path.
  final Map<String, _EditedFile> _edited = {};

  /// How many edits were made.
  int get made => _made;

  int _made = 0;

  /// The absolute paths of the files edited that hold something else than
  /// before the first edit: the model may have undone its own.
  List<String> get changed => [
    for (final MapEntry(key: path, value: edited) in _edited.entries)
      if (!listEquals(edited.before, edited.after)) path,
  ];

  /// Replaces the single occurrence of [oldText] in [path] with
  /// [newText], or every one when [all], and answers with the lines it
  /// changed.
  ///
  /// Throws a [FormatException] when [oldText] is missing or, unless
  /// [all], not unique, showing where it, or its first line, is, so the
  /// model can retry without reading the file.
  Future<String> replaceInFile(
    String path,
    String oldText,
    String newText, {
    bool all = false,
  }) async {
    final content = await _read.files.readToEdit(path);
    final starts = oldText.isEmpty
        ? const <int>[]
        : [for (final match in oldText.allMatches(content)) match.start];
    if (starts.isEmpty) {
      throw FormatException(
        _nearMatches(content, oldText, 'old_text not found in $path. '),
      );
    }
    if (starts.length > 1 && !all) {
      final excerpts = FileExcerpts(content);
      throw FormatException(
        FileExcerpts.joinedWithin(
          'old_text occurs ${starts.length} times in $path: include more of '
          'the lines around the one to change, or set replace_all to '
          'true to change them all.\n',
          starts.map((start) => excerpts.of(start, start + oldText.length)),
        ),
      );
    }
    if (all) {
      final saved = await write(path, content.replaceAll(oldText, newText));
      return '$saved Replaced ${starts.length.count(AppStrings.occurrenceNoun)}.';
    }
    final start = starts.single;
    final replaced = content.replaceRange(
      start,
      start + oldText.length,
      newText,
    );
    final saved = await write(path, replaced);
    return '$saved Now '
            '${FileExcerpts(replaced).of(start, start + newText.length)}'
        .truncated(AppMetric.aiReadFileChars);
  }

  /// Writes [content] to the project file at [path] and runs
  /// [CodeEditHooks.onFileWritten] with its absolute path.
  Future<String> write(String path, String content) async {
    final files = _read.files;
    final absolute = files.resolve(path);
    final before = switch (_edited[absolute]) {
      final edited? => edited.before,
      null => await files.bytesOf(path),
    };
    await files.write(path, content);
    _made++;
    _edited[absolute] = (before: before, after: await files.bytesOf(path));
    await _read.hooks.onFileWritten(absolute);
    return 'Saved ${ProjectPaths(_read.projectPath).relativeOf(absolute)}.';
  }

  /// Puts every file [changed] back as it was before the first edit, a
  /// file created deleted, and returns their paths relative to the project
  /// root; does nothing, returning none, when one of them changed since
  /// its last edit, as the user may have.
  Future<List<String>> putBack() async {
    final files = _read.files;
    final paths = changed;
    for (final path in paths) {
      if (!listEquals(await files.bytesOf(path), _edited[path]?.after)) {
        return const [];
      }
    }
    for (final path in paths) {
      await files.putBack(path, _edited.remove(path)?.before);
      await _read.hooks.onFileWritten(path);
    }
    return paths.map(ProjectPaths(_read.projectPath).relativeOf).toList();
  }

  /// The project file that [content], written to the new file [path],
  /// would copy, when files can be renamed; null when there is none.
  /// Asked to rename a file, MiMo wrote a copy of it and edited the
  /// imports by hand, though the rename tool said never to.
  Future<String?> copiedFrom(String path, String content) async {
    final copy = const LineSplitter().convert(content).join('\n').trim();
    if (_read.hooks.renameFile == null ||
        copy.isEmpty ||
        await _read.linesOf(path) != null) {
      return null;
    }
    // Its longest line, which few other files hold
    final probe = const LineSplitter()
        .convert(copy)
        .map((line) => line.trim())
        .reduce(
          (longest, line) => line.length > longest.length ? line : longest,
        );
    final found = await _read.files.search(
      probe,
      limit: AppMetric.aiSearchMaxResults,
    );
    for (final candidate in {
      for (final line in found) line.substring(0, line.indexOf(':')),
    }) {
      if ((await _read.linesOf(candidate))?.join('\n').trim() == copy) {
        return candidate;
      }
    }
    return null;
  }

  /// [heading], then where the first line of [oldText], which [content]
  /// doesn't hold as is, appears once indentation is set aside: most
  /// often the model mistyped the whitespace; nothing more when it
  /// appears nowhere either. Cut to [AppMetric.aiEditHintChars], only the
  /// places that fit read: `}` can be on hundreds of lines.
  static String _nearMatches(String content, String oldText, String heading) {
    final first = const LineSplitter()
        .convert(oldText)
        .map((line) => line.trim())
        .firstWhere((line) => line.isNotEmpty, orElse: () => '');
    if (first.isEmpty) return heading.truncated(AppMetric.aiEditHintChars);
    final matches = first.allMatches(content);
    if (matches.isEmpty) {
      return '${heading}Read the file to copy the text exactly.'.truncated(
        AppMetric.aiEditHintChars,
      );
    }
    final excerpts = FileExcerpts(content);
    return FileExcerpts.joinedWithin(
      '${heading}Its first line is in these lines; copy old_text from them '
      'exactly, whitespace included:\n',
      matches.map((match) => excerpts.of(match.start, match.end)),
    );
  }
}
