import 'package:fide/models/arb_keys.dart';
import 'package:fide/models/dart_imports.dart';
import 'package:fide/models/hardcoded_string.dart';
import 'package:fide/models/l10n_config.dart';
import 'package:fide/models/lookup_field.dart';
import 'package:fide/models/text_edit.dart';

/// Parameter name of the lookup functions passed to a [LookupField].
const String _l10n = 'l10n';

/// The `const` keyword with the spaces after it.
final RegExp _constKeyword = RegExp(r'const\s+');

/// The edits deleting the `const` keyword at each of [offsets] in
/// [content], with the spaces after it; an offset no longer holding one
/// is left out. fCheck gives the offsets of the keywords that would make
/// a localized string's lookup constant.
Set<TextEdit> constKeywordRemovals(String content, Iterable<int> offsets) => {
  for (final offset in offsets)
    if (_constKeyword.matchAsPrefix(content, offset) case final match?)
      TextEdit.remove(offset, match.end),
};

/// Turns [LookupField]s into lookup functions: each field's `String` type
/// becomes `String Function(AppLocalizations l10n)`, each read calls it
/// with the localizations of the `BuildContext` there, each hardcoded
/// string passed to it becomes a lookup of its ARB key, and each other
/// value is passed through as `(_) => value`.
///
/// A read passed straight to another of the fields stays as is: it already
/// is a lookup function.
class LookupRewrite {
  /// Creates the rewrite of [fields] in [contents], the current text of
  /// every file they touch.
  const LookupRewrite({
    required this.fields,
    required this.contents,
    required this.config,
    required this.importUri,
  });

  /// The project's gen-l10n settings.
  final L10nConfig config;

  /// Current text of every file the fields touch, by absolute path.
  final Map<String, String> contents;

  /// The fields to turn into lookup functions.
  final List<LookupField> fields;

  /// Import of the generated localizations class.
  final String importUri;

  /// Whether [argument] is a read of one of the fields, passing its lookup
  /// function on as is.
  bool _isForwarding(LookupFieldArgument argument) =>
      fields.any((field) => field.reads.any((read) => _isSame(argument, read)));

  /// Whether [read] is passed as is to one of the fields.
  bool _isForwarded(LookupFieldRead read) => fields.any(
    (field) => field.arguments.any((argument) => _isSame(argument, read)),
  );

  /// Whether [argument] is exactly [read].
  static bool _isSame(LookupFieldArgument argument, LookupFieldRead read) =>
      argument.path == read.path &&
      argument.offset == read.offset &&
      argument.offset + argument.length == read.end;

  /// Every changed file's new text, the hardcoded [strings] passed to the
  /// fields replaced by lookups under keys from [keys]; with how many were.
  ({Map<String, String> contents, int localized}) apply(
    Iterable<HardcodedString> strings,
    ArbKeys keys,
  ) {
    final byLocation = {
      for (final string in strings) (string.path, string.site.offset): string,
    };
    // Path → its edits; the same keyword removed for two strings is one
    final edits = <String, Set<TextEdit>>{};
    // Arguments passed on as they are, wrapped once the edits inside
    // them are known
    final wrapped = <LookupFieldArgument>[];
    void edit(String path, int offset, int length, String text) =>
        (edits[path] ??= {}).add(TextEdit(offset, length, text));

    var localized = 0;
    for (final field in {for (final f in fields) f.id: f}.values) {
      edit(
        field.path,
        field.typeOffset,
        field.typeLength,
        'String Function(${config.outputClass} $_l10n)',
      );
      for (final argument in field.arguments) {
        if (_isForwarding(argument)) continue;
        final string = byLocation[(argument.path, argument.offset)];
        if (string == null) {
          wrapped.add(argument);
          continue;
        }
        final key = keys.keyFor(string.message);
        edit(
          argument.path,
          argument.offset,
          argument.length,
          '($_l10n) => ${string.message.lookup(_l10n, key)}',
        );
        (edits[argument.path] ??= {}).addAll(
          constKeywordRemovals(
            contents[argument.path]!,
            string.site.constKeywordOffsets,
          ),
        );
        localized++;
      }
      for (final read in field.reads) {
        if (!_isForwarded(read)) {
          edit(read.path, read.end, 0, '(${config.lookup(read.contextName)})');
        }
      }
    }

    for (final argument in wrapped) {
      _wrap(edits[argument.path] ??= {}, argument);
    }

    final changed = <String, String>{};
    for (final MapEntry(key: path, value: fileEdits) in edits.entries) {
      final result = TextEdit.applyAll(contents[path]!, fileEdits);
      final declares = fields.any((field) => field.path == path);
      changed[path] = declares
          ? withImport(result, importUri, isImported: config.isOutputImport)
          : result;
    }
    return (contents: changed, localized: localized);
  }

  /// Adds to [fileEdits] the wrapping of [argument] in a function,
  /// `(_) => …`, moving into the wrapped text the edits [fileEdits] makes
  /// inside it, such as the `const` a nested localized string drops, so no
  /// two edits overlap.
  static void _wrap(Set<TextEdit> fileEdits, LookupFieldArgument argument) {
    final start = argument.offset;
    final end = start + argument.length;
    final inside = [
      for (final edit in fileEdits)
        if (edit.offset >= start && edit.end <= end && edit.offset < end) edit,
    ];
    fileEdits.removeAll(inside);
    final source = TextEdit.applyAll(argument.source, [
      for (final edit in inside)
        TextEdit(edit.offset - start, edit.length, edit.replacement),
    ]);
    fileEdits.add(TextEdit(start, argument.length, '(_) => $source'));
  }
}
