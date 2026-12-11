part of 'view_dialog_analyzer.dart';

/// Collects the dialogs a unit of a view's library builds itself, each
/// with Extract Dialog's plan: see [ViewDialogAnalyzer].
class _DialogFinder extends RecursiveAstVisitor<void> {
  /// Reads [unit] of [library], parsed as [file] for its ignore comments,
  /// at the project-relative [relativePath] of the project at
  /// [projectPath], the package [packageName]; the widgets named in
  /// [apart] are declared outside the views.
  _DialogFinder(
    this.library,
    this.unit,
    this.file, {
    required this.relativePath,
    required this.projectPath,
    required this.packageName,
    required this.apart,
  });

  /// The widgets declared outside the views.
  final Set<String> apart;

  /// The dialogs found, in file order.
  final List<_DialogCall> calls = [];

  /// The unit parsed, for its ignore comments.
  final ParsedSourceFile file;

  /// The view's library, resolved.
  final ResolvedLibraryResult library;

  /// The project's package name; null without one.
  final String? packageName;

  /// The project's folder.
  final String projectPath;

  /// The project-relative path of [unit].
  final String relativePath;

  /// The unit read, resolved.
  final ResolvedUnitResult unit;

  @override
  void visitMethodInvocation(MethodInvocation node) {
    super.visitMethodInvocation(node);
    final shows = node.methodName.name;
    if (!CodeTaxonomy.dialogFunctions.contains(shows) ||
        file.isIgnoredAt(node)) {
      return;
    }
    final builds = _builtBy(node.argumentList);
    if (builds != null && apart.contains(builds)) return;
    final owner = _ownerOf(node);
    calls.add(
      _DialogCall(
        ViewDialog(
          path: relativePath,
          line: file.lineOf(node),
          shows: shows,
          builds: builds,
          owner: owner,
        ),
        _DialogExtraction.plan(this, node.argumentList, owner: owner),
      ),
    );
  }

  /// The project-relative path of the file at [path].
  String relativeOf(String path) => ProjectPaths(projectPath).relativeOf(path);

  /// The builder among [arguments]; null when there is none.
  static Expression? builderOf(ArgumentList arguments) => arguments.arguments
      .whereType<NamedArgument>()
      .where(
        (argument) =>
            ViewDialogAnalyzer.builderArguments.contains(argument.name.lexeme),
      )
      .firstOrNull
      ?.argumentExpression;

  /// What [builder] returns: its expression, or the one statement of its
  /// block returning it; null for any other builder.
  static Expression? returnedBy(Expression? builder) => switch (builder) {
    FunctionExpression(body: ExpressionFunctionBody(:final expression)) =>
      expression,
    FunctionExpression(
      body: BlockFunctionBody(
        block: Block(statements: [ReturnStatement(:final expression?)]),
      ),
    ) =>
      expression,
    _ => null,
  };

  /// The widget the builder among [arguments] returns, such as
  /// `AlertDialog`; null when code can't tell.
  static String? _builtBy(ArgumentList arguments) {
    final builder = builderOf(arguments);
    final returned = switch (builder) {
      FunctionExpression(body: BlockFunctionBody(:final block)) =>
        block.statements.whereType<ReturnStatement>().lastOrNull?.expression,
      _ => returnedBy(builder),
    };
    return returned == null ? null : WidgetCreation.of(returned)?.typeName;
  }

  /// The name of the class [node] is in, a `State` named after its
  /// widget, or of the type its extension extends; null outside both.
  static String? _ownerOf(AstNode node) {
    final declaration = node.thisOrAncestorMatching(
      (node) => node is ClassDeclaration || node is ExtensionDeclaration,
    );
    final element = switch (declaration) {
      ClassDeclaration(:final declaredFragment?) => declaredFragment.element,
      ExtensionDeclaration(:final onClause?) =>
        switch (onClause.extendedType.type) {
          InterfaceType(:final element) => element,
          _ => null,
        },
      _ => null,
    };
    return (WidgetStates.widgetOf(element) ?? element)?.name;
  }
}
