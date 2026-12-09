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
}
