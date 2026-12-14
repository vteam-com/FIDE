part of 'dead_parameter_analyzer.dart';

/// A function, method or constructor of the project and every call of it
/// the [_CallCollector] found.
class _Callable {
  _Callable(this.element) : key = keyOf(element);

  /// The function, as first met.
  final ExecutableElement element;

  /// What tells the function apart, the same across the element models
  /// the analyzer builds, as it builds `lib`'s again for the tests.
  final String key;

  /// Its calls, in the order found.
  final List<_CallSite> sites = [];

  /// The absolute path of the hand-written file of `lib` declaring it;
  /// null for one declared elsewhere, never judged.
  String? declarationPath;

  /// The session resolving [declarationPath], to read it again.
  AnalysisSession? session;

  /// What tells [element] apart, whichever element model it comes from:
  /// its library's file, its name's offset, and its owner's and its own
  /// names, as an unnamed constructor has no name offset.
  static String keyOf(Element element) {
    final fragment = element.firstFragment;
    return [
      fragment.libraryFragment?.source.fullName,
      fragment.nameOffset,
      element.enclosingElement?.name,
      element.name,
    ].join(':');
  }

  /// How many of its calls are in `lib`.
  int get libCallCount => sites.where((site) => site.isLib).length;
}

/// One call of a [_Callable]: where its arguments are, so the fix can drop
/// those it no longer takes, and what each passes.
class _CallSite {
  _CallSite({
    required this.path,
    required this.isLib,
    required this.isHandWritten,
    required this.arguments,
    required this.innerOffset,
    required this.inner,
  });

  /// The arguments, in the order written.
  final List<_Argument> arguments;

  /// The code between the call's parentheses.
  final String inner;

  /// The offset of [inner] in the file.
  final int innerOffset;

  /// Whether the file is written by hand: a generated one is never edited.
  final bool isHandWritten;

  /// Whether the call is in `lib`, not in a test or a tool.
  final bool isLib;

  /// The absolute path of the file calling.
  final String path;

  /// The argument passing the parameter [name]; null when the call leaves
  /// it to its default.
  _Argument? argumentOf(String name) =>
      arguments.where((argument) => argument.parameter == name).firstOrNull;

  /// The edits, in the file at the project-relative [relativePath],
  /// dropping the arguments of the parameters [names]: each with the
  /// comma after it, or before it when last, the trailing comma kept.
  List<SourceEdit> removing(Set<String> names, String relativePath) {
    final removed = [
      for (final argument in arguments) names.contains(argument.parameter),
    ];
    if (!removed.contains(true)) return const [];
    if (!removed.contains(false)) {
      return [_remove(relativePath, arguments.first.offset, _innerEnd)];
    }
    final edits = <SourceEdit>[];
    var index = 0;
    while (index < arguments.length) {
      if (!removed[index]) {
        index++;
        continue;
      }
      var last = index;
      while (last + 1 < arguments.length && removed[last + 1]) {
        last++;
      }
      edits.add(
        last + 1 < arguments.length
            ? _remove(
                relativePath,
                arguments[index].offset,
                arguments[last + 1].offset,
              )
            : _remove(
                relativePath,
                arguments[index - 1].end,
                arguments[last].end,
              ),
      );
      index = last + 1;
    }
    return edits;
  }

  /// The offset just past [inner].
  int get _innerEnd => innerOffset + inner.length;

  /// The edit removing the code from [start] to [end] of the call.
  SourceEdit _remove(String relativePath, int start, int end) => SourceEdit(
    relativePath,
    start,
    inner.substring(start - innerOffset, end - innerOffset),
    '',
  );
}

/// One argument of a [_CallSite]: the parameter it passes and, when a
/// constant, what tells its value apart and how the function's library
/// writes it.
class _Argument {
  _Argument({
    required this.parameter,
    required this.offset,
    required this.end,
    required this.source,
    this.key,
    this.value,
  });

  /// The offset just past it, its name included for a named one.
  final int end;

  /// What tells its value apart from another constant's: its code and the
  /// value it evaluates to; null when it is no constant.
  final String? key;

  /// Its offset, its name included for a named one.
  final int offset;

  /// The name of the parameter it passes.
  final String parameter;

  /// Its value's code, as written.
  final String source;

  /// Its value as the function's library writes it; null when it is no
  /// constant.
  final _ValueCode? value;
}
