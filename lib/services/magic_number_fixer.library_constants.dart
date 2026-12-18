part of 'magic_number_fixer.dart';

/// A constant standing for a number: its [name], and its [declaration]
/// when the number's file must declare it, [isNew].
class _Constant {
  const _Constant(this.name, this.declaration, {required this.isNew});

  /// The code declaring it: `const double _sizedBoxWidth = 16;`.
  final String declaration;

  /// Whether no number named before shares it, so it is declared.
  final bool isNew;

  /// Its name: `_sizedBoxWidth`.
  final String name;
}

/// The constants a library's numbers become, named apart from every name
/// the library already writes, its parts' included, as they share one
/// scope: a constant then shadows nothing, and nothing shadows it.
class _LibraryConstants {
  _LibraryConstants(this._taken);

  /// The constants of [library], none named yet.
  factory _LibraryConstants.of(ResolvedLibraryResult library) =>
      _LibraryConstants({
        for (final unit in library.units)
          for (final token in identifierTokens(unit.unit)) token.lexeme,
      });

  /// The name of a constant without words, and the start of every name.
  static const String _privacyPrefix = '_';

  /// The constants named, by the words, type and code they stand for.
  final Map<String, String> _named = {};

  /// The names the library writes or the constants took.
  final Set<String> _taken;

  /// How many constants were named.
  int get declared => _named.length;

  /// The constant standing for [code], a number of [type] written where
  /// [words] say, the words of its declaration, [ownerWords], telling it
  /// apart from another number written alike elsewhere; shared with the
  /// same number written in the same place.
  _Constant constantFor(
    List<String> words,
    List<String> ownerWords, {
    required String type,
    required String code,
  }) {
    final named = words.isEmpty ? [...ownerWords, _ConstantNamer.value] : words;
    final key = '${named.join(' ')}|$type|$code';
    if (_named[key] case final name?) {
      return _Constant(name, '', isNew: false);
    }
    final base = _identifierOf(named);
    final owned = _identifierOf([...ownerWords, ...named]);
    final name = !_taken.contains(base)
        ? base
        : uniqueName(owned, _taken.contains);
    _taken.add(name);
    _named[key] = name;
    return _Constant(name, 'const $type $name = $code;', isNew: true);
  }

  /// The private lower camel case name joining [words]: `_edgeInsetsAll`.
  static String _identifierOf(List<String> words) {
    final parts = <String>[];
    for (final word in words) {
      for (final part in word.split(_notAlphanumeric)) {
        // `_box`'s `Box` `width` reads `boxWidth`, not `boxBoxWidth`
        if (part.isNotEmpty &&
            part.toLowerCase() != parts.lastOrNull?.toLowerCase()) {
          parts.add(part);
        }
      }
    }
    if (parts.isEmpty) return '$_privacyPrefix${_ConstantNamer.value}';
    final joined = [
      parts.first.uncapitalized,
      for (final part in parts.skip(1)) part.capitalized,
    ].join();
    return withoutLeadingDigit(
      '$_privacyPrefix$joined',
      prefix: _privacyPrefix,
    );
  }

  /// What a word of a name can't hold: `_`, `$` and anything not a letter
  /// or a digit.
  static final RegExp _notAlphanumeric = RegExp('[^A-Za-z0-9]+');
}
