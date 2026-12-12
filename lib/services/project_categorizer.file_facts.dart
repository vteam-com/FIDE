part of 'project_categorizer.dart';

/// What [ProjectCategorizer] looks for in a file's content, worked out
/// once and kept while the file keeps its date and size: for a Dart file,
/// read from its parsed code, for an ARB file, its entries.
class _FileFacts {
  /// Reads the facts of [content], the file at [path] as [stamp]
  /// describes it.
  factory _FileFacts(String path, String content, FileStamp stamp) {
    if (fileExtensionOf(path) == FileExtension.arb) {
      return _FileFacts._(stamp, arbEntries: ArbService.countEntries(content));
    }
    if (!FileTypeUtils.isDartFile(path)) return _FileFacts._(stamp);
    final unit = parseDart(content).unit;
    final calls = _Calls()..visit(unit);
    return _FileFacts._(
      stamp,
      isApp: calls.created.any(CodeTaxonomy.appWidgets.contains),
      showsDialog: calls.invoked.any(CodeTaxonomy.dialogFunctions.contains),
      classes: DeclaredClass.allIn(unit),
    );
  }

  const _FileFacts._(
    this.stamp, {
    this.isApp = false,
    this.showsDialog = false,
    this.classes = const [],
    this.arbEntries,
  });

  /// The file's modification time and size as read.
  final FileStamp stamp;

  /// Whether the file builds an app widget, such as `MaterialApp`,
  /// making it a view.
  final bool isApp;

  /// The classes the file declares, which tell widgets from other classes
  /// with those of the other files ([WidgetKinds]).
  final List<DeclaredClass> classes;

  /// Whether the file calls a function opening a dialog, such as
  /// `showDialog`.
  final bool showsDialog;

  /// Translatable entries, for an ARB file; null for other files and
  /// when not valid ARB.
  final int? arbEntries;
}

/// Collects the classes code creates and the functions it calls, by name.
class _Calls extends RecursiveAstVisitor<void> {
  /// The classes created, by name.
  final Set<String> created = {};

  /// The functions and methods called, by name.
  final Set<String> invoked = {};

  /// Collects what [node] creates and calls.
  void visit(AstNode node) => node.accept(this);

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    _collect(node);
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    invoked.add(node.methodName.name);
    _collect(node);
    super.visitMethodInvocation(node);
  }

  /// Records the class [expression] creates, if any.
  void _collect(Expression expression) {
    if (WidgetCreation.of(expression)?.typeName case final name?) {
      created.add(name);
    }
  }
}
