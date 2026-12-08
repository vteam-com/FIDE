part of 'view_dialog_analyzer.dart';

/// Collects the dialogs a view's file builds itself: see
/// [ViewDialogAnalyzer].
class _DialogFinder extends RecursiveAstVisitor<void> {
  /// Reads [file], the view at the project-relative [path]; the widgets
  /// named in [apart] are declared outside the views.
  _DialogFinder(this.file, this.path, this.apart);

  /// Suffix of the superclass making a class a widget's state.
  static const String _stateSuffix = 'State';

  /// The widgets declared outside the views.
  final Set<String> apart;

  /// The dialogs found, in file order.
  final List<ViewDialog> dialogs = [];

  /// The file read.
  final ParsedSourceFile file;

  /// The project-relative path of [file].
  final String path;

  @override
  void visitMethodInvocation(MethodInvocation node) {
    super.visitMethodInvocation(node);
    final shows = node.methodName.name;
    if (!ViewDialogAnalyzer.showFunctions.contains(shows) ||
        file.isIgnoredAt(node)) {
      return;
    }
    final builds = _builtBy(node.argumentList);
    if (builds != null && apart.contains(builds)) return;
    dialogs.add(
      ViewDialog(
        path: path,
        line: file.lineOf(node),
        shows: shows,
        builds: builds,
        owner: _ownerOf(node.thisOrAncestorOfType<ClassDeclaration>()),
      ),
    );
  }

  /// The widget the builder among [arguments] returns, such as
  /// `AlertDialog`; null when code can't tell.
  static String? _builtBy(ArgumentList arguments) {
    for (final argument in arguments.arguments.whereType<NamedArgument>()) {
      if (!ViewDialogAnalyzer.builderArguments.contains(argument.name.lexeme)) {
        continue;
      }
      final returned = switch (argument.argumentExpression) {
        FunctionExpression(body: ExpressionFunctionBody(:final expression)) =>
          expression,
        FunctionExpression(body: BlockFunctionBody(:final block)) =>
          block.statements.whereType<ReturnStatement>().lastOrNull?.expression,
        _ => null,
      };
      return returned == null ? null : WidgetCreation.of(returned)?.typeName;
    }
    return null;
  }

  /// The name of [declaration], a `State` named after its widget; null
  /// outside a class.
  static String? _ownerOf(ClassDeclaration? declaration) {
    if (declaration == null) return null;
    final superclass = declaration.extendsClause?.superclass;
    final widget = superclass?.name.lexeme.endsWith(_stateSuffix) ?? false
        ? superclass?.typeArguments?.arguments.firstOrNull
        : null;
    return widget is NamedType
        ? widget.name.lexeme
        : declaration.namePart.typeName.lexeme;
  }
}
