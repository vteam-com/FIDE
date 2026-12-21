import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:fcheck/fcheck.dart' as fcheck;
import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/arb_keys.dart';
import 'package:fide/models/arb_message.dart';
import 'package:fide/models/arb_translation.dart';
import 'package:fide/models/icu_message.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/model_reply.dart';
import 'package:fide/models/quick_fix.dart';
import 'package:fide/models/string_rewrite.dart';
import 'package:fide/models/unique_name.dart';
import 'package:fide/services/arb_service.dart';
import 'package:fide/services/chat_model.dart';
import 'package:fide/services/hardcoded_string_finder.dart';
import 'package:fide/services/l10n_generator.dart';
import 'package:fide/services/project_config_reader.dart';

/// A text sent to the model: its key, unique in its request, the text and
/// where it appears.
typedef _Request = ({String key, String text, String? description});

/// What a translation run keeps: the texts to write by ARB file, key by
/// key, the keys identical to the template by file, and the count of
/// translations left out by reason.
typedef _Translated = ({
  Map<String, Map<String, String>> byFile,
  Map<String, Set<String>> reviewedByFile,
  Map<String, int> skipped,
});

/// Translates ARB keys with the local model in short batches, FIDE writing
/// the ARB files itself: the model only ever sees a list of texts to
/// translate and returns the list translated, never the files, so it stays
/// fast and cannot break them. A plural or select message is sent as the
/// texts of its cases ([IcuMessage]), FIDE keeping its structure, as a
/// local model translates `other` and moves the braces.
class ArbTranslator {
  /// Creates a translator asking [_model], reading project settings with
  /// [_config], regenerating through [_generator] and reading and writing
  /// ARB files with [arb].
  const ArbTranslator(
    this._model,
    this._config,
    this._generator, {
    required this._arb,
  });

  /// Reason for translations that lost a placeholder of the template.
  static const String lostPlaceholder = 'that lost a {placeholder}';

  /// Reason for translations with a brace or placeholder the template
  /// lacks, which would break the message.
  static const String addedBraces = 'with a { or } of their own';

  /// Reason for keys the model gave no translation for.
  static const String noReply = 'with no reply from the model';

  /// `@key` description telling fCheck that a translation identical to the
  /// template is intended.
  static const String reviewedDescription = 'reviewed';

  /// Texts per model request.
  static const int _batchSize = AppMetric.aiTranslateBatch;

  /// Field of a request item naming its ARB key.
  static const String _keyField = 'key';

  /// Field of a request item holding the text to translate.
  static const String _textField = 'text';

  /// Field of a request item saying where the text appears.
  static const String _descriptionField = 'description';

  /// The number sign a plural's case writes its count with.
  static const String _pluralCount = '#';

  /// Separator of a key and the cases leading to a text of its message.
  static const String _caseSeparator = '.';

  /// Reasoning a thinking model may leave in its reply.
  static final RegExp _thinking = RegExp(r'<think>[\s\S]*?</think>');

  final ChatModel _model;

  final ProjectConfigReader _config;

  final L10nGenerator _generator;

  final ArbService _arb;

  /// The keys fCheck found missing, empty, untranslated or with wrong
  /// placeholders in the project at [projectPath]'s other languages.
  Future<List<ArbTranslation>> plan(
    String projectPath,
    fcheck.ProjectMetrics metrics,
  ) async {
    final config = await _config.l10nConfig(projectPath);
    final template = config.templateParts;
    final templatePath = config.templatePathIn(projectPath);
    if (template == null || !await File(templatePath).exists()) return [];
    final source = await _arb.read(templatePath) ?? const {};
    return [
      for (final issue in metrics.localizationIssues)
        if (issue.languageCode != template.locale)
          for (final detail in issue.details)
            if (QuickFix.translateKeys.solves(detail) &&
                source[detail.key] is String)
              ArbTranslation(
                key: detail.key,
                source: source[detail.key] as String,
                description: ArbMessage.descriptionOf(
                  source[ArbKeys.metadataKeyOf(detail.key)],
                ),
                language: issue.languageName,
                arbPath: config.arbPathFor(projectPath, issue.languageCode),
              ),
    ];
  }

  /// Asks the model for [translations] in batches per language, telling
  /// [onProgress] about each batch, writes the ones keeping every
  /// placeholder and adding no brace to their ARB files and regenerates the classes of the
  /// project at [projectPath]. A translation identical to the template is
  /// marked [reviewedDescription], so fCheck stops flagging it. When the
  /// model fails or [cancel] stops it, the translations so far are still
  /// saved before the error is thrown.
  Future<StringRewrite> apply(
    String projectPath,
    List<ArbTranslation> translations, {
    void Function(String)? onProgress,
    AiCancelToken? cancel,
  }) async {
    final _Translated done = (byFile: {}, reviewedByFile: {}, skipped: {});
    final byLanguage = <String, List<ArbTranslation>>{};
    for (final translation in translations) {
      (byLanguage[translation.language] ??= []).add(translation);
    }
    Object? failure;
    for (final MapEntry(key: language, value: pending) in byLanguage.entries) {
      failure = await _translateLanguage(
        language,
        pending,
        done,
        onProgress: onProgress,
        cancel: cancel,
      );
      if (failure != null) break;
    }
    await _writeArbs(done);
    final byFile = done.byFile;
    final written = byFile.values.fold(0, (sum, keys) => sum + keys.length);
    if (written > 0) await _generator.generateClasses(projectPath);
    final result = StringRewrite(
      action: LocalizationStrings.translated,
      // A text the same in both languages, such as a name, is translated
      rewritten: written,
      changedFiles: byFile.keys.toList(),
      skipped: done.skipped,
    );
    if (failure != null) {
      throw Exception('${result.summary}, then the model failed: $failure');
    }
    return result;
  }

  /// Asks the model for the [pending] translations into [language] in
  /// batches, telling [onProgress] about each, adding them to [done]; the
  /// model's error, which stops the run, else null.
  Future<Object?> _translateLanguage(
    String language,
    List<ArbTranslation> pending,
    _Translated done, {
    void Function(String)? onProgress,
    AiCancelToken? cancel,
  }) async {
    for (var start = 0; start < pending.length; start += _batchSize) {
      final batch = pending.sublist(
        start,
        math.min(start + _batchSize, pending.length),
      );
      onProgress?.call(
        LocalizationStrings.translatingBatch(
          start + 1,
          start + batch.length,
          pending.length.count(AppStrings.keyNoun),
          language,
        ),
      );
      final messages = [
        for (final translation in batch) IcuMessage.parse(translation.source),
      ];
      final List<String> texts;
      try {
        texts = await _translate(
          _requestsOf(batch, messages),
          language,
          cancel,
        );
      } catch (e) {
        return e;
      }
      _keep(batch, messages, texts, done);
    }
    return null;
  }

  /// Adds to [done] the [texts] translated for [batch], whose sources
  /// parse as [messages], in order; a translation with a problem is
  /// counted as skipped.
  static void _keep(
    List<ArbTranslation> batch,
    List<IcuMessage> messages,
    List<String> texts,
    _Translated done,
  ) {
    var next = 0;
    for (final (index, translation) in batch.indexed) {
      final message = messages[index];
      final sources = message.texts;
      final translated = texts.sublist(next, next += sources.length);
      final problem = [
        for (final (index, source) in sources.indexed)
          _problemOf(source, translated[index]),
      ].nonNulls.firstOrNull;
      if (problem != null) {
        HardcodedStringFinder.count(done.skipped, problem);
        continue;
      }
      final text = message.withTexts(translated);
      (done.byFile[translation.arbPath] ??= {})[translation.key] = text;
      if (text == translation.source) {
        (done.reviewedByFile[translation.arbPath] ??= {}).add(translation.key);
      }
    }
  }

  /// Writes [done]'s translations to their ARB files, marking those
  /// identical to the template [reviewedDescription].
  Future<void> _writeArbs(_Translated done) async {
    for (final MapEntry(key: path, value: entries) in done.byFile.entries) {
      await _arb.update(path, (arb) {
        arb.addAll(entries);
        for (final key in done.reviewedByFile[path] ?? const <String>{}) {
          final metadataKey = ArbKeys.metadataKeyOf(key);
          final metadata = arb[metadataKey];
          arb[metadataKey] = {
            if (metadata is Map) ...metadata,
            ArbMessage.descriptionKey: reviewedDescription,
          };
        }
      });
    }
  }

  /// The requests for the texts of [messages], those of [translations]'
  /// sources, in order: a text of a plural or select keyed by its key and
  /// the cases leading to it, such as `photoCount.other`, which tell the
  /// model the form to write.
  static List<_Request> _requestsOf(
    List<ArbTranslation> translations,
    List<IcuMessage> messages,
  ) {
    final keys = <String>{};
    final requests = <_Request>[];
    for (final (index, translation) in translations.indexed) {
      for (final text in messages[index].texts) {
        final key = uniqueName(
          [translation.key, ...text.cases].join(_caseSeparator),
          keys.contains,
        );
        keys.add(key);
        requests.add((
          key: key,
          text: text.text,
          description: translation.description,
        ));
      }
    }
    return requests;
  }

  /// Why [translation] of [source] can't be written: no reply, a lost
  /// `{placeholder}` (or a plural's `#`), or a brace the source lacks;
  /// null when it can.
  static String? _problemOf(IcuText source, String translation) {
    if (translation.isEmpty) return noReply;
    Set<String> placeholdersOf(String text) => {
      for (final match in ArbMessage.placeholderPattern.allMatches(text))
        match[0]!,
    };
    final kept = placeholdersOf(source.text);
    if (!kept.every(translation.contains) ||
        (source.cases.isNotEmpty &&
            source.text.contains(_pluralCount) &&
            !translation.contains(_pluralCount))) {
      return lostPlaceholder;
    }
    final braces = translation.replaceAll(ArbMessage.placeholderPattern, '');
    if (!placeholdersOf(translation).every(kept.contains) ||
        braces.contains('{') ||
        braces.contains('}')) {
      return addedBraces;
    }
    return null;
  }

  /// The texts of [requests], app interface texts in English, translated
  /// into [language] by the model in one request, keeping every
  /// `{placeholder}`; the same number of items, empty for each text
  /// without a usable reply.
  ///
  /// The model sees each text with its key and description, which say
  /// where it appears, such as whether "Open" is a menu item or a state,
  /// but never the files, so a short list stays fast on a local model.
  /// Throws an [AiServiceException] when the request fails.
  Future<List<String>> _translate(
    List<_Request> requests,
    String language,
    AiCancelToken? cancel,
  ) async {
    final items = [
      for (final request in requests)
        {
          _keyField: request.key,
          _textField: request.text,
          _descriptionField: ?request.description,
        },
    ];
    final response = await _model.generate(
      '''
Translate the "text" of each item of this JSON array of app interface texts from English to $language.
Each item's "key" and "description" tell where the text appears in the app: use them to pick the right meaning and wording, and do not translate them. A key ending with a plural case, such as ".=1" or ".other", is that form of the text.
Keep every {placeholder} exactly as written. Reply with only a JSON array of the translated texts, as strings, in the same order and with the same number of items.

${jsonEncode(items)}''',
      AppDuration.aiGenerateTimeout,
      cancel: cancel,
    );
    final reply = response.replaceAll(_thinking, '');
    final start = reply.indexOf('[');
    final end = reply.lastIndexOf(']');
    final none = List.filled(requests.length, '');
    if (start < 0 || end < start) return none;
    try {
      final Object? decoded = jsonDecode(reply.substring(start, end + 1));
      if (decoded is! List) return none;
      return [
        for (final text in _repliedTexts(decoded, requests) ?? none)
          text.trim().unquoted,
      ];
    } on FormatException {
      return none;
    }
  }

  /// The translation of each of [requests] in the model's reply [items]: the
  /// strings asked for, in order, or, as a model may answer in the shape
  /// of the request, items whose [_textField] is translated, matched by
  /// their [_keyField] when they have one; empty for a text without one.
  /// Null when [items] matches neither shape.
  static List<String>? _repliedTexts(
    List<Object?> items,
    List<_Request> requests,
  ) {
    final byKey = {
      for (final item in items)
        if (item case {
          _keyField: final String key,
          _textField: final String text,
        })
          key: text,
    };
    if (byKey.isNotEmpty) {
      return [for (final request in requests) byKey[request.key] ?? ''];
    }
    if (items.length != requests.length) return null;
    return [
      for (final item in items)
        switch (item) {
          final String text => text,
          {_textField: final String text} => text,
          _ => '',
        },
    ];
  }
}
