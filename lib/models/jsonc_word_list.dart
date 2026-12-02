import 'dart:convert';

/// A list of words kept under a key of the root object of a JSON file
/// that may hold comments and trailing commas (JSONC), as VS Code's
/// `settings.json` and cSpell's `cspell.json` do: [read] finds it, [write]
/// rewrites that array alone, the rest of the file kept as written.
class JsoncWordList {
  /// Creates the list under [key] of the root object.
  const JsoncWordList(this.key);

  /// The key of the root object holding the list, such as `cSpell.words`.
  final String key;

  /// Indentation of a file whose own can't be told: two spaces, as VS Code
  /// writes its settings.
  static const String defaultIndent = '  ';

  /// The words of the list in [text]; none when the key is missing.
  List<String> read(String text) => _arrayIn(_tokensOf(text))?.words ?? [];

  /// The 1-based line of the key in [text]; null when it is missing.
  int? lineIn(String text) {
    final array = _arrayIn(_tokensOf(text));
    return array == null
        ? null
        : '\n'.allMatches(text.substring(0, array.keyStart)).length + 1;
  }

  /// [text] with [words] added to the list, sorted ignoring case, each
  /// word once; the key is added at the end of the root object when it is
  /// missing, and the object when [text] is blank.
  String write(String text, Iterable<String> words) {
    final tokens = _tokensOf(text);
    final array = _arrayIn(tokens);
    final merged = JsoncWordList.merged([...?array?.words, ...words]);
    if (text.trim().isEmpty) {
      return '{\n${_entry(merged, defaultIndent)}\n}\n';
    }
    final indent = _indentOf(text, tokens);
    if (array != null) {
      final keyIndent = _lineIndentAt(text, array.keyStart);
      return text.replaceRange(
        array.start,
        array.end,
        _arrayText(merged, keyIndent, indent),
      );
    }
    final close = tokens.lastWhere((token) => token.text == '}');
    final previous = tokens[tokens.indexOf(close) - 1];
    final needsComma = previous.text != '{' && previous.text != ',';
    // Right after the last value, so the comments before `}` stay
    return text.replaceRange(
      previous.end,
      previous.end,
      '${needsComma ? ',' : ''}\n${_entry(merged, indent)}',
    );
  }

  /// `"key": [...]` at [indent], its words one per line.
  String _entry(List<String> words, String indent) =>
      '$indent${jsonEncode(key)}: ${_arrayText(words, indent, indent)}';

  /// The array of [words] for a key indented by [keyIndent], its words one
  /// level of [indent] deeper.
  static String _arrayText(
    List<String> words,
    String keyIndent,
    String indent,
  ) => words.isEmpty
      ? '[]'
      : '[\n${words.map((word) => '$keyIndent$indent${jsonEncode(word)}').join(',\n')}\n$keyIndent]';

  /// [words] sorted ignoring case, each once whatever its case, as a word
  /// list keeps them.
  static List<String> merged(List<String> words) {
    final byLower = <String, String>{};
    for (final word in words) {
      byLower.putIfAbsent(word.toLowerCase(), () => word);
    }
    return byLower.values.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  }

  /// The indentation of the root object's first key in [text], one level;
  /// [defaultIndent] when it has none.
  static String _indentOf(String text, List<_Token> tokens) {
    final first = tokens.length > 1 && tokens[1].isString ? tokens[1] : null;
    final indent = first == null ? '' : _lineIndentAt(text, first.start);
    return indent.isEmpty ? defaultIndent : indent;
  }

  /// The spaces and tabs starting the line of [offset] in [text].
  static String _lineIndentAt(String text, int offset) {
    final lineStart = text.lastIndexOf('\n', offset - 1) + 1;
    final line = text.substring(lineStart, offset);
    return line.substring(0, line.length - line.trimLeft().length);
  }

  /// The list under [key] of the root object among [tokens]; null when the
  /// key is missing or holds no array.
  _Array? _arrayIn(List<_Token> tokens) {
    var depth = 0;
    for (var i = 0; i < tokens.length; i++) {
      final token = tokens[i];
      if (token.opens) depth++;
      if (token.closes) depth--;
      // A key, its colon, then its value
      final valueAt = i + _keyToValue;
      final isKey =
          depth == 1 &&
          token.isString &&
          valueAt < tokens.length &&
          tokens[i + 1].text == ':';
      if (!isKey || token.value != key) continue;
      final open = tokens[valueAt];
      if (open.text != '[') return null;
      final words = <String>[];
      for (var j = valueAt + 1; j < tokens.length; j++) {
        final item = tokens[j];
        if (item.text == ']') {
          return _Array(token.start, open.start, item.end, words);
        }
        if (item.isString) words.add(item.value);
      }
      return null;
    }
    return null;
  }

  /// The tokens of [text]: strings, punctuation and other literals, its
  /// whitespace and comments left out.
  static List<_Token> _tokensOf(String text) {
    final tokens = <_Token>[];
    var i = 0;
    while (i < text.length) {
      final char = text[i];
      final next = i + 1 < text.length ? text[i + 1] : '';
      if (char.trim().isEmpty) {
        i++;
      } else if (char == '/' && next == '/') {
        final end = text.indexOf('\n', i);
        i = end < 0 ? text.length : end;
      } else if (char == '/' && next == '*') {
        final end = text.indexOf('*/', i + _commentMarker);
        i = end < 0 ? text.length : end + _commentMarker;
      } else if (char == '"') {
        var end = i + 1;
        while (end < text.length && text[end] != '"') {
          end += text[end] == r'\' ? _escapeLength : 1;
        }
        end = end < text.length ? end + 1 : text.length;
        tokens.add(_Token(text.substring(i, end), i));
        i = end;
      } else if (_punctuation.contains(char)) {
        tokens.add(_Token(char, i));
        i++;
      } else {
        var end = i + 1;
        while (end < text.length &&
            text[end].trim().isNotEmpty &&
            !_punctuation.contains(text[end])) {
          end++;
        }
        tokens.add(_Token(text.substring(i, end), i));
        i = end;
      }
    }
    return tokens;
  }

  /// Tokens from a key to its value: past the key and its colon.
  static const int _keyToValue = 2;

  /// Characters of a comment's start and end markers (`/*`, `*/`).
  static const int _commentMarker = 2;

  /// Characters of an escape in a string, such as `\"`.
  static const int _escapeLength = 2;

  /// The characters of JSON's structure.
  static const String _punctuation = '{}[]:,';
}

/// The list found under the key: where the key and the array are, and its
/// words.
class _Array {
  const _Array(this.keyStart, this.start, this.end, this.words);

  /// Offset after the array's `]`.
  final int end;

  /// Offset of the key's opening quote.
  final int keyStart;

  /// Offset of the array's `[`.
  final int start;

  /// The strings in the array.
  final List<String> words;
}

/// A token of a JSONC text: [text], from [start].
class _Token {
  const _Token(this.text, this.start);

  /// Offset of the token in the text.
  final int start;

  /// The token as written.
  final String text;

  /// Whether the token closes an object or an array.
  bool get closes => text == '}' || text == ']';

  /// Offset after the token.
  int get end => start + text.length;

  /// Whether the token is a string.
  bool get isString => text.startsWith('"');

  /// Whether the token opens an object or an array.
  bool get opens => text == '{' || text == '[';

  /// The string's value, its escapes read; the text of another token.
  String get value {
    if (!isString) return text;
    try {
      return jsonDecode(text) as String;
    } on FormatException {
      return text.substring(1, text.length - 1);
    }
  }
}
