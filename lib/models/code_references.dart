import 'package:fide/constants/data_keys.dart';
import 'package:fide/models/code_span.dart';
import 'package:fide/models/source_location.dart';

/// The places of the project an AI reply's code spans name, such as
/// `` `lib/main.dart` `` or `` `CartScreen` ``, by span text, and the
/// reply with each of them made a link opening its place.
class CodeReferences {
  /// Creates the references to [_places], by the text of the span naming
  /// each.
  const CodeReferences(this._places);

  /// No reference: a reply rendered as written.
  static const CodeReferences none = CodeReferences({});

  /// A code span on one line.
  static final RegExp _span = RegExp(r'`([^`\n]+)`');

  /// What opens a link's text, which a span already linked follows.
  static const String _linkTextStart = '[';

  /// What closes a link's text and opens its target, which a span already
  /// linked precedes.
  static const String _linkTargetStart = '](';

  /// The line opening or closing a fenced code block, whose code isn't
  /// linked.
  static final RegExp _fence = RegExp(r'^\s*(```|~~~)');

  /// A character Markdown reads as a sign, escaped in a link's text so
  /// `__init__` isn't drawn bold.
  static final RegExp _markdownSign = RegExp(r'[\\`*_\[\]<>]');

  /// The places named, by the text of their span.
  final Map<String, SourceLocation> _places;

  /// The span texts linked, in the order [linked] numbers them.
  List<String> get _linked => _places.keys.toList();

  /// Whether no span names a place.
  bool get isEmpty => _places.isEmpty;

  /// The code spans of [markdown] outside fenced code blocks, in order.
  static Iterable<CodeSpan> spansIn(String markdown) sync* {
    var offset = 0;
    var inFence = false;
    for (final line in markdown.split('\n')) {
      if (_fence.hasMatch(line)) {
        inFence = !inFence;
      } else if (!inFence) {
        for (final match in _span.allMatches(line)) {
          // Already a link's text, as in [`text`](target)
          if (line.substring(0, match.start).endsWith(_linkTextStart) &&
              line.substring(match.end).startsWith(_linkTargetStart)) {
            continue;
          }
          yield CodeSpan(
            match.group(1)!,
            offset + match.start,
            offset + match.end,
          );
        }
      }
      offset += line.length + 1;
    }
  }

  /// [markdown] with each span naming a place made a link to it, as
  /// `[text](fide-code:0)`, which [placeOf] reads back: its backticks
  /// dropped, as a code span inside a link is drawn as code, not as a
  /// link.
  String linked(String markdown) {
    if (isEmpty) return markdown;
    final linked = _linked;
    final out = StringBuffer();
    var written = 0;
    for (final span in spansIn(markdown)) {
      final index = linked.indexOf(span.text);
      if (index < 0) continue;
      out
        ..write(markdown.substring(written, span.start))
        ..write(
          '[${span.text.replaceAllMapped(_markdownSign, (sign) => '\\${sign[0]}')}]'
          '(${DataKeys.codeLinkScheme}:$index)',
        );
      written = span.end;
    }
    return (out..write(markdown.substring(written))).toString();
  }

  /// The place a link [href] of [linked] opens; null for any other link,
  /// such as a web page's.
  SourceLocation? placeOf(String href) {
    final uri = Uri.tryParse(href);
    if (uri == null || uri.scheme != DataKeys.codeLinkScheme) return null;
    final index = int.tryParse(uri.path);
    final linked = _linked;
    if (index == null || index < 0 || index >= linked.length) return null;
    return _places[linked[index]];
  }
}
