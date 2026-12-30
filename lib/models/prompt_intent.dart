import 'package:fide/models/flutter_platform.dart';
import 'package:fide/models/name_rename.dart';
import 'package:fide/models/platform_request.dart';

/// What a prompt to the AI panel asks for, read from its words by code,
/// not left to the model: a local model given tools to edit files with
/// edits them even for "2+2=".
class PromptIntent {
  /// Not instantiated: a namespace for [asksForChange] and
  /// [refersToOpenFile].
  const PromptIntent._();

  /// Verbs a request to change the code, or to run a command on it such
  /// as `flutter pub upgrade`, starts with.
  static const Set<String> _changeVerbs = {
    'add',
    'adjust',
    'align',
    'append',
    'apply',
    'center',
    'change',
    'clean',
    'convert',
    'correct',
    'create',
    'delete',
    'disable',
    'document',
    'downgrade',
    'drop',
    'edit',
    'enable',
    'extract',
    'fix',
    'format',
    'generate',
    'implement',
    'improve',
    'inline',
    'insert',
    'install',
    'introduce',
    'localize',
    'make',
    'merge',
    'migrate',
    'modify',
    'move',
    'optimize',
    'refactor',
    'regenerate',
    'remove',
    'rename',
    'reorder',
    'replace',
    'resize',
    'rewrite',
    'run',
    'set',
    'simplify',
    'sort',
    'split',
    'swap',
    'translate',
    'update',
    'upgrade',
    'use',
    'wrap',
    'write',
  };

  /// A polite or conversational opening before the request's verb.
  static final RegExp _opening = RegExp(
    r"^(please|pls|kindly|now|then|also|ok|okay|go ahead and|let's|lets|"
    r"can you|could you|would you|will you|"
    r"i want you to|i'd like you to|i need you to)\b[\s,]*",
  );

  /// The first word of a text, followed by a space or nothing: `add(x);`
  /// in pasted code is a call, not a request.
  static final RegExp _firstWord = RegExp(r'^[a-z]+(?=\s|$)');

  /// Code quoted in the prompt, fenced or inline, whose lines are no
  /// request: "why does this crash?" over a fenced `update(user);`.
  static final RegExp _code = RegExp(r'```[\s\S]*?(?:```|$)|`[^`\n]*`');

  /// What ends a line or a sentence, each of which may hold the request:
  /// a dot only before a space, so `user.update()` stays one word.
  static final RegExp _clauseEnd = RegExp(r'(?:[\n!?;]|\.(?=\s|$))+');

  /// Words saying what the code still lacks, which ask for a change in a
  /// statement, as "the language menu needs to have Portuguese added"
  /// does; "has to do with" says what something is about, not what it needs.
  static final RegExp _requirement = RegExp(
    r'\b(needs? to|should|must|(?:has|have) to(?!\s+do\s+with)|is missing|'
    r'are missing|lacks?)\b',
  );

  /// Words a question, or a request for an answer, starts with, which no
  /// requirement turns into a request to change the code: "should I use
  /// Riverpod", "explain why the menu should rebuild".
  static final RegExp _questionStart = RegExp(
    r'^\s*(what|why|how|where|when|which|who|whose|is|are|was|were|do|'
    r'does|did|can|could|should|would|will|shall|must|may|might|have|has|'
    r'tell|explain|show|describe|list|find|summarize|summarise)\b',
  );

  /// Words naming the whole project, which "this" or "current" then
  /// points at instead of the open file.
  static const String _wholeProject =
      'project|app|application|codebase|code base|repo|repository|'
      'workspace|package';

  /// Words pointing at the file open in the editor: "this", "current" or
  /// "selected", unless they point at the whole project, as "this
  /// project" does, which got MiMo reading only the open file when asked
  /// for a typo in the project.
  static final RegExp _openFile = RegExp(
    r'\b(?:(?:this|current|selected)\b(?!\s+(?:whole\s+|entire\s+)?(?:'
    '$_wholeProject'
    r')\b)|here|open file|the file|my file)\b',
    caseSensitive: false,
  );

  /// Whether [prompt] asks to change the code: past a polite opening such
  /// as "please" or "can you", one of its lines or sentences starts with
  /// a verb such as fix, add or rename, as "we added Portuguese\nadd it to
  /// the language menu" does on its second line; or, unless it is a
  /// question, one of its clauses not asking for an answer says what the
  /// code needs, as "the menu needs to have Portuguese added" does. Code
  /// quoted in it is left out. Anything else, such as a question or "2+2=",
  /// asks for an answer.
  static bool asksForChange(String prompt) {
    final text = prompt.toLowerCase().replaceAll(_code, ' ');
    final clauses = [
      for (final clause in text.split(_clauseEnd)) _withoutOpening(clause),
    ];
    return clauses.any(
          (clause) =>
              _changeVerbs.contains(_firstWord.firstMatch(clause)?.group(0)),
        ) ||
        (!text.contains('?') &&
            !_questionStart.hasMatch(clauses.first) &&
            clauses.any(
              (clause) =>
                  _requirement.hasMatch(clause) &&
                  !_questionStart.hasMatch(clause),
            ));
  }

  /// [clause], lowercase, trimmed and past its polite openings.
  static String _withoutOpening(String clause) {
    var text = clause.trim();
    for (
      var rest = text.replaceFirst(_opening, '');
      rest != text;
      rest = text.replaceFirst(_opening, '')
    ) {
      text = rest;
    }
    return text;
  }

  /// Words asking for every match, not one: "all", "every", "each", "any",
  /// "list" or "everything".
  static final RegExp _allMatches = RegExp(
    r'\b(all|every|each|any|list|everything)\b',
    caseSensitive: false,
  );

  /// Whether [prompt] asks for every match rather than one, so an answer
  /// that stopped early must say what it may have missed; "find a typo"
  /// asks for one, and stopping once it's found is the job done.
  static bool asksForAll(String prompt) => _allMatches.hasMatch(prompt);

  /// Whether [prompt] points at the file open in the editor, as "this
  /// file" or "here" do.
  static bool refersToOpenFile(String prompt) => _openFile.hasMatch(prompt);

  /// Words asking who uses something: calls, uses, references, callers,
  /// what depends on it or what a change would break.
  static final RegExp _usesTopic = RegExp(
    r'\b(calls?|called|calling|callers?|uses?|used|using|usages?|'
    r'references?|referenced|depends?|dependents?|affects?|affected|'
    r'breaks?|impact)\b',
    caseSensitive: false,
  );

  /// Words asking what is wrong with the code.
  static final RegExp _problemsTopic = RegExp(
    r'\b(errors?|warnings?|lints?|wrong|problems?|issues?|bugs?|broken|'
    r'fails?|failing|compiles?|diagnostics?)\b',
    caseSensitive: false,
  );

  /// Words about misspelled words.
  static final RegExp _spellingTopic = RegExp(
    r'\b(typos?|misspell\w*|misspelt|spelling)\b',
    caseSensitive: false,
  );

  /// Whether the request [prompt] is about misspelled words, so an edit is
  /// offered `fix_spelling`.
  static bool asksAboutSpelling(String prompt) =>
      _spellingTopic.hasMatch(prompt);

  /// A platform's name, as people write it.
  static final String _platform =
      '(?:${FlutterPlatform.spokenNames.join('|')}|desktop)';

  /// What follows a platform's name that is about the platform itself, as
  /// "add a web view" and "an Android app bundle" are not.
  static const String _platformItself =
      r'(?=\s*(?:$|[.,!?;]|(?:and|as|too|also|to|from|in|platforms?|targets?|'
      r'versions?|folder)\b|app\s*(?:$|[.,!?;])))';

  /// Words adding a platform to the app or removing one: a verb, then the
  /// platform; or the support of one.
  static final RegExp _platformsTopic = RegExp(
    r'\b(?:add|create|delete|disable|drop|enable|remove|target)\s+'
    r'(?:(?:support|for|the|a|an|platform)\s+)*'
    '$_platform$_platformItself|'
    '\\b$_platform'
    r'\s+support\b|\bsupport(?:s|ing)?\s+(?:(?:for|the)\s+)*'
    '$_platform$_platformItself',
    caseSensitive: false,
  );

  /// Whether the request [prompt] adds a platform to the app or removes
  /// one, so an edit is offered `add_platform` and `remove_platform`.
  static bool asksAboutPlatforms(String prompt) =>
      _platformsTopic.hasMatch(prompt);

  /// Words about what imports or depends on what.
  static final RegExp _dependenciesTopic = RegExp(
    r'\b(imports?|imported|importing|importers?|depends?|dependents?|'
    r'depending|dependenc(?:y|ies)|reach(?:es|ing)?|affects?|affected|'
    r'breaks?|impact)\b',
    caseSensitive: false,
  );

  /// Words naming a file of code: a Dart file's name, or the word itself.
  static final RegExp _file = RegExp(
    r'(?:\.dart|\bfiles?)\b',
    caseSensitive: false,
  );

  /// Whether [prompt] asks what a file imports or what depends on it, so
  /// it is offered `file_dependencies`: `find_references` tells who uses a
  /// declaration, and a search only the direct imports.
  static bool asksAboutFileDependencies(String prompt) =>
      _dependenciesTopic.hasMatch(prompt) && _file.hasMatch(prompt);

  /// Words naming what FIDE's analyses find: typos, dead or duplicated
  /// code, hardcoded text, contrast, coverage, packages out of date.
  static final RegExp _findingsTopic = RegExp(
    r'\b(?:(?:dead|unused|unreachable|duplicated?|untested) '
    r'(?:code|files?|class(?:es)?|functions?|methods?|parameters?|'
    r'packages?|dependenc(?:y|ies))|'
    r'duplications?|hard-?coded|untranslated|missing translations?|'
    r'(?:import|circular) (?:cycles?|imports?|dependenc(?:y|ies))|'
    r'leaked|secrets|contrast|wcag|outdated|out of date|coverage|untested|'
    r'magic numbers?|undocumented|code quality|quality issues?|'
    r'code smells?|technical debt)\b',
    caseSensitive: false,
  );

  /// Words pointing at the whole project, as "this app" does.
  static final RegExp _thisProject = RegExp(
    r'\b(?:this|the|my|our|current|whole|entire)\s+(?:'
    '$_wholeProject'
    r')\b',
    caseSensitive: false,
  );

  /// Whether [prompt] asks for what FIDE's analyses find, so it is offered
  /// `project_findings`: by its name, as "find the typos" does, or, when a
  /// question, by asking what is wrong with the whole project. An edit
  /// fixing "the errors of my app" gets `diagnostics` alone, never a list
  /// of everything else it could change.
  static bool asksAboutFindings(String prompt) =>
      asksAboutSpelling(prompt) ||
      _findingsTopic.hasMatch(prompt) ||
      (asksAboutProblems(prompt) &&
          _thisProject.hasMatch(prompt) &&
          !asksForChange(prompt));

  /// Words asking what changed in the code.
  static final RegExp _changesTopic = RegExp(
    r'\b(chang(e|es|ed)|commits?|committed|diffs?|recent|recently|'
    r'history|modified|today|yesterday|since|broke)\b',
    caseSensitive: false,
  );

  /// Whether the question [prompt] asks who uses something, so it is
  /// offered `find_references`; offered every reading tool, gemma4
  /// answered more questions without reading the code.
  static bool asksAboutUses(String prompt) => _usesTopic.hasMatch(prompt);

  /// Whether the question [prompt] asks what is wrong with the code, so
  /// it is offered `diagnostics`: offered it, gemma4 asked "which class
  /// runs dart analyze?" answered that the tool runs it.
  static bool asksAboutProblems(String prompt) =>
      _problemsTopic.hasMatch(prompt);

  /// Whether the question [prompt] asks what changed in the code, so it
  /// is offered `git_changes`.
  static bool asksAboutChanges(String prompt) => _changesTopic.hasMatch(prompt);

  /// Words asking about the tests.
  static final RegExp _testsTopic = RegExp(
    r'\b(tests?|testing|tested|specs?)\b',
    caseSensitive: false,
  );

  /// Whether the request [prompt] is about the tests (writing them, making
  /// them pass, a failure from a test run), so an edit is offered
  /// `run_tests`.
  static bool asksAboutTests(String prompt) => _testsTopic.hasMatch(prompt);

  /// Words asking for more of the code to be run by the tests, not for a
  /// change to a view or report of the coverage.
  static final RegExp _coverageTopic = RegExp(
    r'\b(?:improv(?:e|es|ing)|increas(?:e|es|ing)|rais(?:e|es|ing)|boosts?|'
    r'better|more|higher|complete)\b.{0,30}\bcoverage\b'
    r'(?!\s+(?:view|card|panel|report|tab|badge|gauge|button|marks?)\b)',
    caseSensitive: false,
  );

  /// Whether the request [prompt] asks to improve the code coverage, as
  /// "add a test to improve code coverage" does, which code then leads:
  /// left to the agent, it searched the project for what to test, and
  /// kept a test after 10 minutes without knowing whether it helped.
  static bool asksToCover(String prompt) => _coverageTopic.hasMatch(prompt);

  /// Words asking to rename something.
  static final RegExp _renameTopic = RegExp(
    r'\b(renam(e|es|ed|ing)|call(ed)? it)\b',
    caseSensitive: false,
  );

  /// Whether the request [prompt] asks to rename something, so an edit is
  /// offered `rename_symbol`.
  static bool asksToRename(String prompt) => _renameTopic.hasMatch(prompt);

  /// A request that is only a rename: "rename [the method] A to B [in
  /// path.dart]", one line, a polite opening allowed.
  static final RegExp _plainRename = RegExp(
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
  static NameRename? plainRename(String prompt) {
    final match = _plainMatch(_plainRename, prompt);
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
  static final RegExp _plainPlatform = RegExp(
    r'^(?:(?<adds>add|create|enable)|delete|disable|drop|remove)\s+'
    r'(?:(?:support|for|the|platform)\s+)*'
    '(?<platform>${FlutterPlatform.spokenNames.join('|')})'
    r'(?:\s+(?:support|platform|target|version|folder))*'
    '(?:\\s+(?:to|from|in|for)\\s+(?:this|the|my|our)\\s+(?:$_wholeProject))?'
    r'\s*\.?$',
    caseSensitive: false,
  );

  /// The platform [prompt] asks to add or remove and nothing else, so code
  /// does it at once, whatever the model loaded; null for any other
  /// request, one naming two platforms included.
  static PlatformRequest? plainPlatformRequest(String prompt) {
    final match = _plainMatch(_plainPlatform, prompt);
    final platform = FlutterPlatform.named(match?.namedGroup('platform') ?? '');
    return match == null || platform == null
        ? null
        : PlatformRequest(platform, adds: match.namedGroup('adds') != null);
  }

  /// What [pattern] matches of [prompt] past its polite opening, when it
  /// is one line.
  static RegExpMatch? _plainMatch(RegExp pattern, String prompt) {
    final text = prompt.trim();
    if (text.contains('\n')) return null;
    // The opening is matched in lowercase; the names keep their case
    return pattern.firstMatch(
      text.substring(text.length - _withoutOpening(text.toLowerCase()).length),
    );
  }
}
