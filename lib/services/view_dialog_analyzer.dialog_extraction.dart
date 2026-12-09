part of 'view_dialog_analyzer.dart';

/// What Extract Dialog makes of a dialog, named by the user: the [edits]
/// to the view, the [created] file, and the base of the name proposed.
typedef _Draft = ({
  List<SourceEdit> edits,
  Map<String, String> created,
  String nameBase,
});

/// Extract Dialog's [_Draft] for a dialog, or why code can't make it.
typedef _Plan = ({_Draft? draft, String? noFix});

/// Plans Extract Dialog: the widget a view's dialog builder returns
/// moves into a new `StatelessWidget` in the dialogs folder, the
/// builder's context becoming its `build`'s, and every value it reads
/// from the view (a local, a field or method of the view, one of its
/// widget's fields) a field the view passes; the view calls the new
/// widget instead, and drops the imports only the dialog used.
///
/// Code can't move a dialog that changes the view's state, reads its
/// `context`, `mounted` or other `State` members, or names something
/// private to the view or declared in it, which the dialog would have to
/// import back: the plan says why instead.
///
/// A [_DialogCapture] reads the dialog, this class plans the edits and
/// imports, and [_DialogWidgetCode] writes the new widget.
class _DialogExtraction {
  _DialogExtraction._(this._capture);

  /// The framework classes the new widget's code names.
  static const List<String> _frameworkNames = [
    'BuildContext',
    'StatelessWidget',
    'Widget',
  ];

  /// The suffix of the proposed name.
  static const String _dialogSuffix = 'Dialog';

  /// What a view's name ends with, left out of the proposed name.
  static final RegExp _viewSuffix = RegExp(r'(?:Screen|Page|View)$');

  /// Why a builder passed by name can't move.
  static const String _byName =
      'No automatic fix: its builder is not written in place.';

  /// Why a builder running code before returning its dialog can't move.
  static const String _runsCode =
      'No automatic fix: its builder runs code before returning the dialog.';

  /// Why a project without a package name can't import the new file.
  static const String _noPackage =
      'No automatic fix: the project has no package name.';

  /// What the dialog reads from the view, and why it can't move.
  final _DialogCapture _capture;

  /// Reads the unit holding the dialog.
  _DialogFinder get _finder => _capture.finder;

  /// The widget the builder returns.
  Expression get _dialog => _capture.dialog;

  /// Extract Dialog's plan for the dialog opened with [arguments], in a
  /// unit [finder] reads, inside [owner] when it is in a class.
  static _Plan plan(
    _DialogFinder finder,
    ArgumentList arguments, {
    required String? owner,
  }) {
    final builder = _DialogFinder.builderOf(arguments);
    if (builder is! FunctionExpression) return (draft: null, noFix: _byName);
    final dialog = _DialogFinder.returnedBy(builder);
    if (dialog == null) return (draft: null, noFix: _runsCode);
    final capture = _DialogCapture(finder, dialog, [
      for (final parameter in builder.parameters?.parameters ?? const [])
        ?parameter.declaredFragment?.element,
    ]);
    dialog.accept(capture);
    return _DialogExtraction._(capture)._planned(owner);
  }

  /// The plan once the dialog is read: the new file and the edits to the
  /// view, or why code can't make them.
  _Plan _planned(String? owner) {
    final packageName = _finder.packageName;
    if (packageName == null) _capture.refuse(_noPackage);
    final library = _finder.library;
    final unit = _finder.unit;
    final framework = [
      for (final name in _frameworkNames)
        unit.libraryFragment.scope.lookup(name).getter,
    ];
    if (framework.contains(null)) {
      _capture.refuse(
        'No automatic fix: the view doesn\'t see Flutter\'s widgets.',
      );
    }
    final dialogsFolder = CodeCategory.dialogs.directories.first;
    final newPath = p.join(
      _finder.projectPath,
      dialogsFolder,
      '${SourceFix.widgetFile}.dart',
    );
    final references = <DartReference>[
      ...DartReferenceCollector.collect(_dialog).where((r) => r.needsImport),
      for (final element in [..._capture.typeElements, ...framework.nonNulls])
        (element: element, top: element, prefix: null, needsImport: true),
    ];
    // The members of the view's extension the dialog reads, it is passed
    final extension = _dialog
        .thisOrAncestorOfType<ExtensionDeclaration>()
        ?.declaredFragment
        ?.element;
    final needed = <(ResolvedUnitResult, ImportDirective)>[];
    for (final reference in references) {
      final from = reference.top.library;
      if (from == null ||
          from.uri == ImportScope.dartCore ||
          reference.top == extension) {
        continue;
      }
      if (from == library.element) {
        _capture.refuseDeclared(reference.top.name ?? '');
        continue;
      }
      final provider = ImportScope.providing(library, reference);
      if (provider == null) {
        _capture.refuse(
          'No automatic fix: no import of the view names '
          '${reference.top.name} as the dialog does.',
        );
      } else if (!needed.contains(provider)) {
        needed.add(provider);
      }
    }
    final refusal = _capture.refusal;
    if (refusal != null) return (draft: null, noFix: refusal);

    final importUri = packageUriOf(
      packageName!,
      p.posix.join(
        p.posix.relative(dialogsFolder, from: ProjectPaths.libFolder),
        '${SourceFix.widgetFile}.dart',
      ),
    );
    final directives = {
      for (final (from, directive) in needed)
        ImportScope.directiveFor(from, directive, newPath),
    }.toList()..sort(compareDirectiveLines);
    final edits = [
      _callEdit(importUri),
      ..._unusedImports(needed),
      // A part's imports are its library's
      if (unit.path != library.element.firstFragment.source.fullName)
        _importEdit(library.element.firstFragment.source.fullName, importUri),
    ];
    final base = (owner ?? '').replaceFirst(_viewSuffix, '');
    return (
      draft: (
        edits: edits,
        created: {
          p.posix.join(
            dialogsFolder,
            '${SourceFix.widgetFile}.dart',
          ): _DialogWidgetCode(_capture)
              .write(directives, owner),
        },
        nameBase: '$base$_dialogSuffix',
      ),
      noFix: null,
    );
  }

  /// The edit making the view call the new widget, importing it from
  /// [importUri] unless the view is a part.
  SourceEdit _callEdit(String importUri) {
    final unit = _finder.unit;
    final isPart =
        unit.path != _finder.library.element.firstFragment.source.fullName;
    final arguments = [
      for (final capture in _capture.captures.values)
        '${capture.name}: ${capture.argument}',
    ];
    return SourceEdit(
      _finder.relativePath,
      _dialog.offset,
      unit.content.substring(_dialog.offset, _dialog.end),
      '${arguments.isEmpty ? 'const ' : ''}'
      '${SourceFix.widgetName}(${arguments.join(', ')})',
      importUri: isPart ? null : importUri,
    );
  }

  /// An edit changing nothing at the end of the file at [path], absolute,
  /// importing [importUri] there.
  SourceEdit _importEdit(String path, String importUri) {
    final content = _finder.library.units
        .firstWhere((unit) => unit.path == path)
        .content;
    return SourceEdit(
      _finder.relativeOf(path),
      content.length,
      '',
      '',
      importUri: importUri,
    );
  }

  /// The edits removing the imports of [needed] nothing but the dialog
  /// uses in the view's library.
  Iterable<SourceEdit> _unusedImports(
    List<(ResolvedUnitResult, ImportDirective)> needed,
  ) sync* {
    final outside = [
      for (final unit in _finder.library.units)
        ...DartReferenceCollector.collect(
          unit.unit,
          skip: {_dialog},
        ).where((r) => r.needsImport),
    ];
    for (final (unit, directive) in needed) {
      if (outside.any((r) => ImportScope.provides(directive, r))) continue;
      final content = unit.content;
      final start = TextOffsets.lineStartOf(content, directive.offset);
      final end = TextOffsets.lineEndAfter(content, directive.end);
      yield SourceEdit(
        _finder.relativeOf(unit.path),
        start,
        content.substring(start, end),
        '',
      );
    }
  }
}
