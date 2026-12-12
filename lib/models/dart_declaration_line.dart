import 'package:fide/models/unique_name.dart';

/// Reads what a line of Dart code declares, from its text alone, as a
/// diff shows it: no parsing, as a diff holds pieces of files.
abstract final class DartDeclarationLine {
  /// What starts a private name.
  static const String privatePrefix = '_';

  /// The keywords a declaration line may start with, which [_member]
  /// would take for a name, and [_typedMember] for a type.
  static const Set<String> _keywords = {
    'await',
    'case',
    'const',
    'else',
    'external',
    'factory',
    'final',
    'if',
    'in',
    'is',
    'late',
    'new',
    'return',
    'static',
    'switch',
    'throw',
    'var',
    'yield',
  };

  /// A type declaration: `class FileMover`, `enum AnalyzerReview`,
  /// `typedef DartFileLister`, `class _FooState`; the name in group 1.
  static final RegExp type = RegExp(
    r'^(?:(?:abstract|sealed|final|base|interface|mixin)\s+)*'
    r'(?:class|enum|mixin|extension\s+type|extension|typedef)\s+'
    r'(_?[A-Z]\w*)',
  );

  /// A provider: `final fileMoverProvider = ...`; the name in group 1.
  static final RegExp _provider = RegExp(r'^final\s+(\w+Provider)\b');

  /// A function, method, getter or enum value: `plan(`,
  /// `String get label =>`, `layout('File Layout')`, `_load(`; the name
  /// in group 1.
  static final RegExp _member = RegExp(
    r'^(?:[\w<>?,\[\]. ]+\s)?(?:get\s+)?(_?[a-z]\w*)\s*(?:<[^()]*>)?'
    r'\s*(?:\(|=>|\{)',
  );

  /// A function, method or getter after its type, which a call is not:
  /// `String formatBytes(`, `int get count =>`; the type in the group
  /// [_memberType], the name in the group [_memberName].
  static final RegExp _typedMember = RegExp(
    r'^(?:static\s+)?(?<type>[\w<>?,\[\]]+)\s+(?:get\s+)?'
    r'(?<name>_?[a-z]\w*)\s*(?:<[^()]*>)?\s*(?:\(|=>)',
  );

  /// The group of [_typedMember] holding the member's type.
  static const String _memberType = 'type';

  /// The group of [_typedMember] holding the member's name.
  static const String _memberName = 'name';

  /// The ends of a declaration's line, its body or parameters following.
  static const List<String> _declarationEnds = ['{', '('];

  /// What a function written as an expression has on its line.
  static const String _arrow = '=>';

  /// The public name [code] declares: a type, a provider or a member;
  /// null for none.
  static String? publicName(String code) {
    final name =
        (type.firstMatch(code) ??
                _provider.firstMatch(code) ??
                _member.firstMatch(code))
            ?.group(1);
    return name == null ||
            name.startsWith(privatePrefix) ||
            _keywords.contains(name)
        ? null
        : name;
  }

  /// The name, public or private, [code] declares when it is a type, a
  /// provider, or a function or getter with its type, which a rename may
  /// change; null for any other line, a call above all.
  static String? renamable(String code) {
    if ((type.firstMatch(code) ?? _provider.firstMatch(code))?.group(1)
        case final name?) {
      return name;
    }
    final member = _typedMember.firstMatch(code);
    if (member == null || _keywords.contains(member.namedGroup(_memberType))) {
      return null;
    }
    final declares =
        code.contains(_arrow) || _declarationEnds.any(code.endsWith);
    return declares ? member.namedGroup(_memberName) : null;
  }

  /// [code] without [name], its first use as a whole word, so the lines
  /// of a declaration renamed read alike.
  static String unnamed(String code, String name) =>
      code.replaceFirst(wholeIdentifier(name), '\u0000');
}
