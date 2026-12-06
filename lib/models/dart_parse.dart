import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';

/// [content] parsed as Dart in the latest language version, keeping what
/// parses when the code has errors, as code being edited often does.
ParseStringResult parseDart(String content) =>
    parseString(content: content, throwIfDiagnostics: false);

/// The members of [declaration], a class, mixin, enum or extension; none
/// for any other declaration.
List<ClassMember> membersOf(CompilationUnitMember declaration) =>
    switch (declaration) {
      ClassDeclaration(:final body) => body.members,
      MixinDeclaration(:final body) => body.members,
      EnumDeclaration(:final body) => body.members,
      ExtensionDeclaration(:final body) => body.members,
      _ => const [],
    };
