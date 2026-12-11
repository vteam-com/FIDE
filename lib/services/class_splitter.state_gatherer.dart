part of 'class_splitter.dart';

/// Moves the `State` of each widget a [_SplitPlan]'s file declares from
/// the part file holding it right after its widget, as the `State` is part
/// of it.
class _StateGatherer {
  /// Creates the step filling [_plan].
  _StateGatherer(this._plan);

  final _SplitPlan _plan;

  /// Moves the `State` of each widget the plan's file declares from the
  /// other unit of the library holding it, a part file, right after its
  /// widget. A part file left without declarations goes, with its `part`
  /// directive: [_SplitPlan.merged] records it.
  Future<void> gather() async {
    final filePath = _plan.filePath;
    final library = await _plan.libraryContaining(filePath);
    final unit = _SplitPlan.unitAt(library, filePath);
    final widgets = {
      for (final declaration
          in unit.unit.declarations.whereType<ClassDeclaration>())
        declaration.declaredFragment!.element: declaration,
    };
    // Text edits by path and offset: two at one offset make one edit
    final edits = <String, Map<int, TextEdit>>{};
    void edit(String path, int offset, int length, String text) =>
        (edits[path] ??= {}).update(
          offset,
          (earlier) => TextEdit(
            offset,
            earlier.length + length,
            earlier.replacement + text,
          ),
          ifAbsent: () => TextEdit(offset, length, text),
        );
    for (final other in library.units) {
      if (other.path == filePath) continue;
      final declarations = other.unit.declarations;
      var moved = 0;
      for (final state in declarations.whereType<ClassDeclaration>()) {
        final widget =
            widgets[WidgetStates.widgetOf(state.declaredFragment!.element)];
        if (widget == null || _SplitPlan.isLeftAlone(other, state)) continue;
        final range = _SourceRanges.declarationRange(other, state);
        edit(other.path, range.offset, range.end - range.offset, '');
        edit(
          filePath,
          widget.end,
          0,
          '\n\n${other.content.substring(range.offset, range.end).trim()}',
        );
        _plan.gathered.add(state.namePart.typeName.lexeme);
        moved++;
      }
      final part = moved == declarations.length && moved > 0
          ? _partDirectiveOf(library, other.path)
          : null;
      if (part != null) {
        final (holder, directive) = part;
        final line = TextEdit.wholeLines(
          holder.content,
          directive.offset,
          directive.end,
        );
        edit(holder.path, line.offset, line.end - line.offset, '');
        edits.remove(other.path);
        _plan.merged[other.path] = filePath;
      }
    }
    if (edits.isEmpty) return;
    for (final MapEntry(key: path, value: changes) in edits.entries) {
      await _plan.recordBaseline(path);
      _plan.write(
        path,
        TextEdit.applyAll(
          _SplitPlan.unitAt(library, path).content,
          changes.values,
        ),
      );
    }
    await _plan.analysis.applyChanges();
  }

  /// The unit of [library] holding the `part` directive naming the part
  /// file at [path], with it; null when none names it by a relative URI.
  static (ResolvedUnitResult, PartDirective)? _partDirectiveOf(
    ResolvedLibraryResult library,
    String path,
  ) {
    for (final unit in library.units) {
      for (final directive in unit.unit.directives.whereType<PartDirective>()) {
        final uri = directive.uri.stringValue;
        if (uri != null &&
            !uri.contains(':') &&
            p.normalize(p.join(p.dirname(unit.path), uri)) == path) {
          return (unit, directive);
        }
      }
    }
    return null;
  }
}
