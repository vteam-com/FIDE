part of 'repeated_settings_analyzer.dart';

/// Normalizes the code of a widget's settings for the [_CallCollector],
/// so settings written alike compare equal.
class _SettingCode {
  const _SettingCode._();

  /// Code standing for state read by a setting, compared by shape only.
  static const String stateMark = r'$';

  /// Whitespace, `const` and trailing commas, which don't change a setting.
  static final RegExp noise = RegExp(r'\bconst\b|\s+|,(?=\s*[)\]}])');

  /// [code] with whitespace collapsed.
  static String collapsed(String code) => code.replaceAll(RegExp(r'\s+'), ' ');

  /// [expression]'s code with its state reads replaced by [stateMark] and
  /// what doesn't change it removed.
  static String normalized(Expression expression, String content) {
    final finder = _StateFinder();
    expression.accept(finder);
    final buffer = StringBuffer();
    var at = expression.offset;
    for (final state in finder.found..sort((a, b) => a.offset - b.offset)) {
      buffer
        ..write(content.substring(at, state.offset))
        ..write(stateMark);
      at = state.end;
    }
    buffer.write(content.substring(at, expression.end));
    return buffer.toString().replaceAll(noise, '');
  }

  /// The value of a number literal, negated or not; null for anything
  /// else.
  static num? numberOf(AstNode node) => switch (node) {
    IntegerLiteral(:final value) => value,
    DoubleLiteral(:final value) => value,
    _ => null,
  };
}
