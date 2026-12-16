import 'package:fide/models/arb_message.dart';

/// A text of an ICU message to translate: the words between its braces,
/// with the [cases] leading to it, such as `['other']` for the `other`
/// case of a plural; empty for a text outside any plural or select.
typedef IcuText = ({String text, List<String> cases});

/// A run of an ICU message as written: text to translate, with the case
/// selectors leading to it, or structure kept as is.
typedef _Part = ({String value, bool isText, List<String> cases});

/// An argument choosing a case: `{count, plural,`.
final RegExp _choice = RegExp(
  r'\{\s*\w+\s*,\s*(?:plural|select|selectordinal)\s*,',
);

/// A case selector and its opening brace: ` =1{`, ` other {`,
/// ` offset:1 =0{`.
final RegExp _case = RegExp(r'\s*(?:offset:\d+\s+)?([=\w]+)\s*\{');

/// Spaces, then the brace closing a choice argument.
final RegExp _choiceEnd = RegExp(r'\s*\}');

/// An ARB message read as ICU, such as
/// `{count, plural, =1{1 report} other{{count} reports}}`: its structure
/// (arguments, `plural` / `select` keywords, case selectors, braces),
/// which stays as written, and the [texts] between them, the only parts a
/// translation changes.
///
/// A local model given a whole plural translates `other` and moves its
/// braces, which `flutter gen-l10n` then refuses; given only [texts], it
/// can't break the message.
class IcuMessage {
  /// Reads [message]; a message with no plural or select, or one this
  /// can't read, is a single text.
  factory IcuMessage.parse(String message) {
    final parts = <_Part>[];
    try {
      _readMessage(message, 0, const [], parts, closing: false);
    } on FormatException {
      return IcuMessage._([(value: message, isText: true, cases: const [])]);
    }
    return IcuMessage._(parts);
  }

  const IcuMessage._(this._parts);

  final List<_Part> _parts;

  /// The texts to translate, in order, trimmed, without the blank ones.
  List<IcuText> get texts => [
    for (final part in _parts)
      if (part.isText && part.value.trim().isNotEmpty)
        (text: part.value.trim(), cases: part.cases),
  ];

  /// The message with [translations] in place of [texts], in the same
  /// order, each keeping the spaces around the text it replaces.
  String withTexts(List<String> translations) {
    final message = StringBuffer();
    var index = 0;
    for (final part in _parts) {
      final value = part.value;
      final core = value.trim();
      if (!part.isText || core.isEmpty) {
        message.write(value);
        continue;
      }
      final start = value.indexOf(core);
      message
        ..write(value.substring(0, start))
        ..write(translations[index++])
        ..write(value.substring(start + core.length));
    }
    return message.toString();
  }

  /// Reads the text, placeholders and choices of [source] from [position]
  /// into [parts], up to the `}` closing its case when [closing], else to
  /// the end; returns the position of that `}` or the end. Throws a
  /// [FormatException] on any other argument or unbalanced braces.
  static int _readMessage(
    String source,
    int position,
    List<String> cases,
    List<_Part> parts, {
    required bool closing,
  }) {
    final text = StringBuffer();
    void flush() {
      if (text.isEmpty) return;
      parts.add((value: text.toString(), isText: true, cases: cases));
      text.clear();
    }

    var at = position;
    while (at < source.length) {
      final char = source[at];
      if (char == '}') {
        if (!closing) throw const FormatException('Unopened }');
        flush();
        return at;
      }
      if (char != '{') {
        text.write(char);
        at++;
        continue;
      }
      final placeholder = ArbMessage.placeholderPattern.matchAsPrefix(
        source,
        at,
      );
      if (placeholder != null) {
        text.write(placeholder[0]);
        at = placeholder.end;
        continue;
      }
      final choice = _choice.matchAsPrefix(source, at);
      if (choice == null) throw const FormatException('Unknown argument');
      flush();
      at = _readChoice(source, choice, cases, parts);
    }
    if (closing) throw const FormatException('Unclosed {');
    flush();
    return at;
  }

  /// Reads the cases of the choice argument [choice] opens in [source]
  /// into [parts]; returns the position after its closing `}`.
  static int _readChoice(
    String source,
    Match choice,
    List<String> cases,
    List<_Part> parts,
  ) {
    void structure(String value) =>
        parts.add((value: value, isText: false, cases: const []));

    structure(choice[0]!);
    var at = choice.end;
    while (true) {
      final end = _choiceEnd.matchAsPrefix(source, at);
      if (end != null) {
        structure(end[0]!);
        return end.end;
      }
      final selector = _case.matchAsPrefix(source, at);
      if (selector == null) throw const FormatException('Bad case');
      structure(selector[0]!);
      at = _readMessage(
        source,
        selector.end,
        [...cases, selector[1]!],
        parts,
        closing: true,
      );
      structure('}');
      at++;
    }
  }
}
