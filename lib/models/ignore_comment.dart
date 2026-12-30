/// A `// ignore:` comment suppressing analyzer findings: the [codes] it
/// names, a leading run of comma-separated codes, and the [reason] written
/// after the last of them, kept as written.
class IgnoreComment {
  const IgnoreComment._(this.codes, this.reason);

  /// What starts a line comment.
  static const String _lineComment = '//';

  /// What starts a suppression, after its `//`.
  static const String _prefix = 'ignore:';

  /// Separates the codes a suppression names.
  static const String _separator = ',';

  /// How fCheck's codes start, a file's opt-outs among them.
  static const String fcheckCodePrefix = 'fcheck_';

  /// The findings a dead declaration's suppression names, moot once it
  /// goes.
  static const Set<String> unusedCodes = {
    'unused_local_variable',
    'unused_element',
    'unused_field',
  };

  /// The codes after `ignore:`, comma-separated, then the reason: a word
  /// after a code with no comma before it starts the reason.
  static final RegExp _codesThenReason = RegExp(
    r'^\s*(?<codes>[\w.=/-]+(?:\s*,\s*[\w.=/-]+)*)(?<reason>.*)$',
    dotAll: true,
  );

  /// A comment skipping checks at the end of a line of Dart, the names
  /// after the colon.
  static final RegExp _endingDartLine = RegExp(r'//\s*ignore\s*:(.*)$');

  /// [_endingDartLine]'s twin for a line of YAML.
  static final RegExp _endingYamlLine = RegExp(r'#\s*ignore\s*:(.*)$');

  /// Whether [line], of Dart unless [inYaml], ends with a comment skipping
  /// the check named [code], alone or among others parted by commas.
  static bool skipsLine(String line, String code, {bool inYaml = false}) {
    final comment = inYaml ? _endingYamlLine : _endingDartLine;
    final names = comment.firstMatch(line)?.group(1)?.split(_separator);
    return names?.any((name) => name.trim() == code) ?? false;
  }

  /// The codes suppressed, in the order written.
  final List<String> codes;

  /// What follows the last code, its leading space included; empty when
  /// nothing does.
  final String reason;

  /// [comment] read as a suppression; null when it is no `// ignore:`
  /// comment naming a code.
  static IgnoreComment? parse(String comment) {
    if (!comment.startsWith(_lineComment)) return null;
    final text = comment.substring(_lineComment.length).trim();
    if (!text.startsWith(_prefix)) return null;
    final match = _codesThenReason.firstMatch(text.substring(_prefix.length));
    if (match == null) return null;
    return IgnoreComment._([
      for (final code in match.namedGroup('codes')!.split(_separator))
        code.trim(),
    ], match.namedGroup('reason')!.trimRight());
  }

  /// [comment] suppressing only the codes it [keeps], its reason after
  /// them; empty when it keeps none; any comment but a suppression as it
  /// is.
  static String keeping(String comment, bool Function(String code) keeps) {
    final parsed = parse(comment);
    if (parsed == null) return comment;
    final left = parsed.codes.where(keeps).toList();
    return left.isEmpty
        ? ''
        : '$_lineComment $_prefix ${left.join('$_separator ')}'
              '${parsed.reason}';
  }

  /// [comment] without its suppression of the [unusedCodes] a dead
  /// declaration's removal makes moot: the other codes stay, the comment
  /// going, empty, when none is left; any other comment as it is.
  static String withoutUnusedCodes(String comment) =>
      keeping(comment, (code) => !unusedCodes.contains(code));
}
