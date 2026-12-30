import 'package:fide/models/flutter_platform.dart';
import 'package:fide/models/name_rename.dart';
import 'package:fide/models/platform_request.dart';
import 'package:fide/models/prompt_intent.dart';
import 'package:fide/models/status_tone.dart';

/// Reads a prompt asking plainly for one thing FIDE's code does, and
/// nothing else, so it is done at once, whatever the model loaded; a
/// prompt saying anything more is left to the model.
abstract final class PlainRequest {
  /// A request that is only a rename: "rename [the method] A to B [in
  /// path.dart]", one line, a polite opening allowed.
  static final RegExp _rename = RegExp(
    r'^rename\s+(?:the\s+)?(?:(?:class|enum|mixin|extension|type|method|'
    r'function|getter|setter|field|property|variable|constant|member)\s+)?'
    r'`?(?<name>[A-Za-z_$][\w$]*(?:\.[A-Za-z_$][\w$]*)?)`?'
    r'\s+to\s+`?(?<newName>[A-Za-z_$][\w$]*)`?'
    r'(?:\s+in\s+`?(?<path>[\w./-]+\.dart)`?)?\s*\.?$',
    caseSensitive: false,
  );

  /// The rename [prompt] asks for and nothing else, so code makes it at
  /// once instead of the model; null for any other request, a file's
  /// rename included, as its new name holds a dot. Asked "Rename the
  /// method _addSample to _addSampleProduct", qwen3-coder offered
  /// rename_symbol still searched, replaced twice and built, 4 steps.
  static NameRename? rename(String prompt) {
    final match = _matchOf(_rename, prompt);
    if (match == null) return null;
    return NameRename(
      match.namedGroup('name')!,
      match.namedGroup('newName')!,
      path: match.namedGroup('path'),
    );
  }

  /// A request that is only a platform added or removed: "add [support for
  /// the] web [platform] [to this app]", one line, a polite opening
  /// allowed.
  static final RegExp _platform = RegExp(
    r'^(?:(?<adds>add|create|enable)|delete|disable|drop|remove)\s+'
    r'(?:(?:support|for|the|platform)\s+)*'
    '(?<platform>${FlutterPlatform.spokenNames.join('|')})'
    r'(?:\s+(?:support|platform|target|version|folder))*'
    '(?:\\s+(?:to|from|in|for)\\s+(?:this|the|my|our)\\s+(?:${PromptIntent.wholeProject}))?'
    r'\s*\.?$',
    caseSensitive: false,
  );

  /// The platform [prompt] asks to add or remove and nothing else, so code
  /// does it at once, whatever the model loaded; null for any other
  /// request, one naming two platforms included.
  static PlatformRequest? platform(String prompt) {
    final match = _matchOf(_platform, prompt);
    final platform = FlutterPlatform.named(match?.namedGroup('platform') ?? '');
    return match == null || platform == null
        ? null
        : PlatformRequest(platform, adds: match.namedGroup('adds') != null);
  }

  /// A request that is only to fix what `dart analyze` finds: "fix [all]
  /// [the] errors [and warnings] [of this project]", one line, a polite
  /// opening allowed.
  static final RegExp _problems = RegExp(
    r'^(?:clean\s+up|clear|correct|fix|remove|repair|resolve|solve)\s+'
    r'(?:(?:all|any|every|my|of|our|the|these|those)\s+)*'
    r'(?:(?:analy[sz]er|build|code|compil\w+|dart|flutter|lint(?:er)?)\s+)*'
    '(?<kinds>$_kind(?:\\s*(?:,|and|&|or)\\s*(?:(?:all|the)\\s+)*$_kind)*)'
    '(?:\\s+(?:in|of|from|for)\\s+(?:this|the|my|our)\\s+'
    '(?:whole\\s+|entire\\s+)?(?:${PromptIntent.wholeProject}))?'
    r'\s*[.!]?$',
    caseSensitive: false,
  );

  /// A kind of problem `dart analyze` finds, as people name it.
  static const String _kind =
      r'(?:errors?|hints?|infos?|issues?|lints?|problems?|warnings?)';

  /// How serious the problems [prompt] asks to fix are, when it asks for
  /// that alone, so code fixes what it can before any model reads one; null
  /// for any other request, one naming what is wrong included.
  static Set<StatusTone>? problems(String prompt) {
    final kinds = _matchOf(_problems, prompt)?.namedGroup('kinds');
    if (kinds == null) return null;
    final named = kinds.toLowerCase();
    return {
      if (named.contains('error')) StatusTone.error,
      if (named.contains('warning')) StatusTone.warning,
      for (final info in const ['hint', 'info', 'lint'])
        if (named.contains(info)) StatusTone.info,
      for (final every in const ['issue', 'problem'])
        if (named.contains(every)) ...const [
          StatusTone.error,
          StatusTone.warning,
          StatusTone.info,
        ],
    };
  }

  /// What [pattern] matches of [prompt] past its polite opening, when it
  /// is one line.
  static RegExpMatch? _matchOf(RegExp pattern, String prompt) {
    final text = prompt.trim();
    if (text.contains('\n')) return null;
    // The opening is matched in lowercase; the names keep their case
    return pattern.firstMatch(
      text.substring(
        text.length - PromptIntent.withoutOpening(text.toLowerCase()).length,
      ),
    );
  }
}
