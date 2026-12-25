part of 'unused_code_finder.dart';

/// Plans the removal of the dead code the analyzer reports in one file:
/// each declaration nothing references with its documentation, each
/// variable or field nothing reads with the writes and initializers only
/// setting it, each label nothing jumps to, each run of statements
/// nothing reaches.
class _FileCutter {
  _FileCutter(this._result, this._path, {required this._library});

  /// The file resolved.
  final ResolvedUnitResult _result;

  /// Its project-relative path.
  final String _path;

  /// Every file of its library resolved, where a private name may be set.
  final List<ResolvedUnitResult> _library;

  /// The constructor initializers going, each with the removals taking
  /// it, cut once all are known, as two neighbours going share a comma.
  final Map<ConstructorFieldInitializer, List<TextEdit>> _initializers = {};

  /// The file's text.
  String get _content => _result.content;

  /// The removals of [found], the file's dead code diagnostics; adds to
  /// [kept] why each it can't remove stays.
  List<DeadCodeRemoval> removalsOf(List<Diagnostic> found, List<String> kept) {
    final removals = <DeadCodeRemoval>[];
    for (final diagnostic in found) {
      final offset = diagnostic.offset;
      final node = NameLocator.nodeAt(_result.unit, offset);
      final code = diagnostic.diagnosticCode.lowerCaseName;
      final end = offset + diagnostic.length;
      final name = switch (code) {
        DataKeys.deadCode => QualityStrings.unreachableCode,
        DataKeys.unusedLabel =>
          node.thisOrAncestorOfType<Label>()?.name.lexeme ??
              _content.substring(offset, end),
        _ => _content.substring(offset, end),
      };
      final where = DeadCodeRemoval.whereOf(
        _path,
        _result.lineInfo.lineAt(offset),
        name,
      );
      final cuts = switch (code) {
        DataKeys.deadCode => _unreached(node, offset, end),
        DataKeys.unusedLabel => _label(node),
        _ => _declaration(node, name, where, kept),
      };
      if (cuts == null) {
        // A declaration's refusal is worded where it is found
        if (code == DataKeys.deadCode || code == DataKeys.unusedLabel) {
          kept.add(QualityStrings.keptNotWholeStatements(where));
        }
        continue;
      }
      removals.add(
        DeadCodeRemoval(path: _path, name: name, where: where, cuts: cuts),
      );
    }
    _cutInitializers();
    return removals;
  }

  /// The cuts removing the declaration named [name] whose name [node]
  /// holds, with the writes only setting it; null, adding to [kept] why,
  /// when it stays.
  List<TextEdit>? _declaration(
    AstNode node,
    String name,
    String where,
    List<String> kept,
  ) {
    final declaration = node.thisOrAncestorOfType<Declaration>();
    final fragment = declaration?.declaredFragment;
    final reason = switch (declaration) {
      _ when fragment == null || fragment.name != name =>
        QualityStrings.whereNotFound(where),
      EnumConstantDeclaration() => QualityStrings.keptEnumValue(where),
      ConstructorDeclaration(:final parent?)
          when parent.childEntities
                  .whereType<ConstructorDeclaration>()
                  .length ==
              1 =>
        QualityStrings.keptOnlyConstructor(where),
      _ => null,
    };
    if (reason != null) {
      kept.add(reason);
      return null;
    }
    if (declaration is VariableDeclaration) {
      return _variable(declaration, fragment!.element, where, kept);
    }
    final target = switch (declaration?.parent) {
      final FunctionDeclarationStatement statement => statement,
      _ => declaration!,
    };
    return [?DeadDeclarationCut.of(target, _content)];
  }

  /// The cuts removing [variable], declaring [element], and the writes
  /// setting it; null, adding to [kept] why, when it stays.
  List<TextEdit>? _variable(
    VariableDeclaration variable,
    Element element,
    String where,
    List<String> kept,
  ) {
    final list = variable.parent;
    final holder = list?.parent;
    final value = variable.initializer;
    // An instance field's value is made with each object, where it may
    // do something
    if (holder is FieldDeclaration &&
        !holder.isStatic &&
        list is VariableDeclarationList &&
        list.lateKeyword == null &&
        value != null &&
        !DeadDeclarationCut.isInert(value)) {
      kept.add(QualityStrings.keptValueMayDoSomething(where));
      return null;
    }
    final cut = DeadDeclarationCut.of(variable, _content);
    if (cut == null) {
      kept.add(QualityStrings.keptWithOtherVariables(where));
      return null;
    }
    final cuts = [cut];
    final initializers = <ConstructorFieldInitializer>[];
    // A local variable is set in its own file only
    final files = holder is VariableDeclarationStatement ? [_result] : _library;
    for (final file in files) {
      for (final use in _UseFinder.of(file.unit, element)) {
        final reason = switch (use) {
          _ when file != _result => QualityStrings.keptSetIn(
            where,
            file.uri.pathSegments.last,
          ),
          FieldFormalParameter() => QualityStrings.keptAsParameter(where),
          ConstructorFieldInitializer(:final expression)
              when !DeadDeclarationCut.isInert(expression) =>
            QualityStrings.keptValueMayDoSomething(where),
          _ => null,
        };
        if (reason != null) {
          kept.add(reason);
          return null;
        }
        if (use is ConstructorFieldInitializer) {
          initializers.add(use);
          continue;
        }
        final write = _writeCut(use);
        if (write == null) {
          kept.add(QualityStrings.keptStillSet(where));
          return null;
        }
        cuts.add(write);
      }
    }
    for (final initializer in initializers) {
      _initializers[initializer] = cuts;
    }
    return cuts;
  }

  /// The cut removing the statement that [use], a name, writes, its value
  /// kept as a statement when it may do something; null when the write
  /// is no statement of a block of its own.
  TextEdit? _writeCut(AstNode use) {
    // The name may be the property written, as in `this._count = 1`
    final target = switch (use.parent) {
      final PrefixedIdentifier prefixed when prefixed.identifier == use =>
        prefixed,
      final PropertyAccess access when access.propertyName == use => access,
      _ => use,
    };
    final writer = target.parent;
    final kept = switch (writer) {
      AssignmentExpression(:final leftHandSide, :final rightHandSide)
          when leftHandSide == target =>
        DeadDeclarationCut.isInert(rightHandSide)
            ? ''
            : '${rightHandSide.toSource()};',
      PrefixExpression(:final operand) when operand == target => '',
      PostfixExpression(:final operand) when operand == target => '',
      _ => null,
    };
    final statement = writer?.parent;
    if (kept == null ||
        statement is! ExpressionStatement ||
        _statementsOf(statement.parent) == null) {
      return null;
    }
    return kept.isEmpty
        ? _cutOf(statement.offset, statement.end)
        : TextEdit.range(statement.offset, statement.end, kept);
  }

  /// The cut removing the label at [node]; null when there is none.
  List<TextEdit>? _label(AstNode node) {
    final label = node.thisOrAncestorOfType<Label>();
    final next = label?.endToken.next;
    if (label == null || next == null) return null;
    return [TextEdit.remove(label.offset, next.offset)];
  }

  /// The cut removing the statements nothing reaches, from [start] to
  /// [end], [node] at [start]; null unless they are whole statements of
  /// one block.
  List<TextEdit>? _unreached(AstNode node, int start, int end) {
    Statement? first;
    for (AstNode? at = node; at != null && at.offset == start; at = at.parent) {
      if (at is Statement && _statementsOf(at.parent) != null) {
        first = at;
        break;
      }
    }
    final siblings = _statementsOf(first?.parent);
    if (first == null || siblings == null) return null;
    final unreached = siblings
        .skip(siblings.indexOf(first))
        .takeWhile((statement) => statement.end <= end)
        .toList();
    if (unreached.isEmpty || unreached.last.end != end) return null;
    return [_cutOf(start, end)];
  }

  /// The statements of [parent], a block or a switch case; null for any
  /// other node.
  static NodeList<Statement>? _statementsOf(AstNode? parent) =>
      switch (parent) {
        Block(:final statements) => statements,
        SwitchMember(:final statements) => statements,
        _ => null,
      };

  /// The cut removing the text from [start] to [end]: their whole lines
  /// when nothing else is on them.
  TextEdit _cutOf(int start, int end) {
    final lineStart = TextOffsets.lineStartOf(_content, start);
    final lineEnd = TextOffsets.lineEndOf(_content, end);
    return _content.substring(lineStart, start).trim().isEmpty &&
            _content.substring(end, lineEnd).trim().isEmpty
        ? TextEdit.wholeLines(_content, start, end)
        : TextEdit.remove(start, end);
  }

  /// Adds to the removals taking each initializer going the cut of its
  /// constructor's initializers: the ones staying, or none, its `:` going
  /// too.
  void _cutInitializers() {
    final constructors = {
      for (final initializer in _initializers.keys)
        initializer.parent as ConstructorDeclaration,
    };
    for (final constructor in constructors) {
      final all = constructor.initializers;
      final staying = [
        for (final initializer in all)
          if (!_initializers.containsKey(initializer)) initializer,
      ];
      final cut = staying.isEmpty
          ? TextEdit.remove(constructor.separator!.previous!.end, all.last.end)
          : TextEdit.range(
              all.first.offset,
              all.last.end,
              staying
                  .map(
                    (initializer) =>
                        _content.substring(initializer.offset, initializer.end),
                  )
                  .join(', '),
            );
      for (final initializer in all) {
        _initializers[initializer]?.add(cut);
      }
    }
  }
}
