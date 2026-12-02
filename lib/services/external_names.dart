import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:fide/models/dart_imports.dart';
import 'package:fide/models/project_files.dart';
import 'package:fide/services/spelling_checker.dart';

/// The names a project's Dart code uses but none of its files declares:
/// those of the SDK and the packages it calls into, which the project
/// can't rename, such as a package's misspelled parameter.
///
/// A name counts as declared where a class, member, variable or
/// parameter of the project takes it, except a member overriding another
/// (`@override`) and a `super.` parameter, which take their name from
/// what they override or pass on. The names in the URIs of its imports
/// and exports of other packages and of the SDK are used too, as
/// `flutter_staggered_grid_view`; the project's own name its files.
class ExternalNames {
  /// The annotation of a member taking its name from the one it overrides.
  static const String _override = 'override';

  /// The external names of the Dart files [contents] holds, by path, in
  /// the project whose package is [ownPackage]; files that are not Dart
  /// are skipped.
  static Set<String> of(Map<String, String> contents, {String? ownPackage}) {
    final declared = <String>{};
    final used = <String>{};
    for (final MapEntry(key: path, value: content) in contents.entries) {
      if (!path.endsWith(ProjectFiles.dartExtension)) continue;
      final unit = parseString(
        content: content,
        path: path,
        throwIfDiagnostics: false,
      ).unit;
      final uses = _UseCollector(ownPackage);
      unit.accept(uses);
      used.addAll(uses.names);
      for (Token token = unit.beginToken; !token.isEof; token = token.next!) {
        if (token.type == TokenType.IDENTIFIER &&
            !uses.offsets.contains(token.offset)) {
          declared.add(token.lexeme);
        }
      }
    }
    return used.difference(declared);
  }
}

/// Collects the names a file uses, with where: every identifier the AST
/// holds as a reference, the names of named arguments, overriding members
/// and `super.` parameters; the other identifier tokens are declarations.
class _UseCollector extends RecursiveAstVisitor<void> {
  /// Creates the collector of a file of the project whose package is
  /// [_ownPackage].
  _UseCollector(this._ownPackage);

  /// The project's package name, whose URIs name its own files.
  final String? _ownPackage;

  /// The names used.
  final Set<String> names = {};

  /// The offsets of the tokens using a name.
  final Set<int> offsets = {};

  @override
  void visitExportDirective(ExportDirective node) {
    _useUri(node.uri.stringValue);
    super.visitExportDirective(node);
  }

  @override
  void visitImportDirective(ImportDirective node) {
    _useUri(node.uri.stringValue);
    super.visitImportDirective(node);
  }

  @override
  void visitFieldDeclaration(FieldDeclaration node) {
    if (_overrides(node.metadata)) {
      node.fields.variables.map((variable) => variable.name).forEach(_use);
    }
    super.visitFieldDeclaration(node);
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    if (_overrides(node.metadata)) _use(node.name);
    super.visitMethodDeclaration(node);
  }

  @override
  void visitNamedArgument(NamedArgument node) {
    _use(node.name);
    super.visitNamedArgument(node);
  }

  @override
  void visitNamedType(NamedType node) {
    _use(node.name);
    super.visitNamedType(node);
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    _use(node.token);
    super.visitSimpleIdentifier(node);
  }

  @override
  void visitSuperFormalParameter(SuperFormalParameter node) {
    _use(node.name);
    super.visitSuperFormalParameter(node);
  }

  /// Records the names of [uri] as used when it names a library of the
  /// SDK or of another package; a relative URI or one of the project's
  /// own package names its files.
  void _useUri(String? uri) {
    if (uri == null || !uri.contains(':')) return;
    if (packageOfUri(uri) case final package? when package == _ownPackage) {
      return;
    }
    names.addAll(
      SpellingChecker.namePattern.allMatches(uri).map((name) => name[0]!),
    );
  }

  /// Records [token] as using its name.
  void _use(Token token) {
    names.add(token.lexeme);
    offsets.add(token.offset);
  }

  /// Whether [metadata] marks a member overriding another.
  static bool _overrides(List<Annotation> metadata) => metadata.any(
    (annotation) => annotation.name.name == ExternalNames._override,
  );
}
