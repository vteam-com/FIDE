import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/models/hand_written_l10n.dart';
import 'package:fide/models/text_edit.dart';
import 'package:fide/models/text_offsets.dart';
import 'package:path/path.dart' as p;

/// Rewrites a file using the hand-written code an ARB migration moves out
/// of the generated localizations class, through its parsed code: each
/// `OutputClass.member` of a moved static drops the class, and the import
/// of the localizations library goes when nothing else names the class.
class L10nCallerRewrite extends RecursiveAstVisitor<void> {
  L10nCallerRewrite._(this._outputClass, this._moved);

  /// The edits dropping the class before each moved static.
  final List<TextEdit> _edits = [];

  final HandWrittenL10n _moved;

  final String _outputClass;

  /// Offsets of the class names the edits drop.
  final Set<int> _dropped = {};

  /// Whether the file names the class anywhere but before a moved static.
  bool _namesClass = false;

  /// Whether the file uses the moved code.
  bool _usesMoved = false;

  /// [content] rewritten for the moved code of [moved]: null when it
  /// imports no library named `<stem>.dart` or uses none of the moved
  /// code. [outputClass] is the generated localizations class.
  static String? rewrite(
    String content, {
    required String stem,
    required String outputClass,
    required HandWrittenL10n moved,
  }) {
    final unit = parseDart(content).unit;
    final imports = [
      for (final directive in unit.directives.whereType<ImportDirective>())
        if (directive.uri.stringValue case final uri?
            when p.posix.basename(uri) == '$stem.dart')
          directive,
    ];
    if (imports.isEmpty) return null;
    final rewrite = L10nCallerRewrite._(outputClass, moved);
    for (final declaration in unit.declarations) {
      declaration.accept(rewrite);
    }
    if (!rewrite._usesMoved) return null;
    return TextEdit.applyAll(content, [
      ...rewrite._edits,
      // Imported only for the moved code
      if (!rewrite._namesClass)
        for (final directive in imports)
          TextEdit.remove(
            TextOffsets.lineStartOf(content, directive.offset),
            TextOffsets.lineEndAfter(content, directive.end),
          ),
    ]);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.target case final SimpleIdentifier target?) {
      _static(target, node.methodName);
    }
    if (node.target != null) _member(node.methodName);
    super.visitMethodInvocation(node);
  }

  @override
  void visitNamedType(NamedType node) {
    if (node.importPrefix == null && node.name.lexeme == _outputClass) {
      _namesClass = true;
    }
    super.visitNamedType(node);
  }

  @override
  void visitPrefixedIdentifier(PrefixedIdentifier node) {
    _static(node.prefix, node.identifier);
    _member(node.identifier);
    super.visitPrefixedIdentifier(node);
  }

  @override
  void visitPropertyAccess(PropertyAccess node) {
    _member(node.propertyName);
    super.visitPropertyAccess(node);
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (node.name == _outputClass && !_dropped.contains(node.offset)) {
      _namesClass = true;
    }
    if (_moved.topLevelNames.contains(node.name)) _usesMoved = true;
  }

  /// Records [name], read after a dot, as a use of the moved code when it
  /// is a moved extension member.
  void _member(SimpleIdentifier name) {
    if (_moved.extensionMembers.contains(name.name)) _usesMoved = true;
  }

  /// Drops [target] before [name] when [target] is the class and [name]
  /// one of its moved statics.
  void _static(SimpleIdentifier target, SimpleIdentifier name) {
    if (target.name != _outputClass ||
        !_moved.staticNames.contains(name.name)) {
      return;
    }
    _edits.add(TextEdit.remove(target.offset, name.offset));
    _dropped.add(target.offset);
    _usesMoved = true;
  }
}
