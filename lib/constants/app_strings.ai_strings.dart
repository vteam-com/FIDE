// ignore: fcheck_hardcoded_strings

part of 'app_strings.dart';

/// Text of the AI panel and the local model: Ollama, the models, the chat and
/// its actions.
class AiStrings {
  AiStrings._();

  /// The reply shown when a review has no project to review.
  static const String openAProjectToReview = 'Open a project to review it.';

  /// Where the agent looks for a declaration when no file is named.
  static const String projectDartCode = "the project's Dart code";

  /// The agent's reply when [name] is declared nowhere in [where], such
  /// as [projectDartCode] or a file's path.
  static String noDeclarationOf(String name, String where) =>
      'No declaration of $name in $where: it may come from a package or the '
      'SDK, or be spelled otherwise.';

  /// The `run {line}` action, as a project command's failure names it.
  static String runCommand(String line) => 'run $line';

  /// The `Below are the duplicate code pairs and repeated string literals fcheck found. Decide which are real duplication worth removing; for each, name the files involved and the shared helper, widget or constant to extract.` text.
  static const String aiReviewDuplicates =
      'Below are the duplicate code pairs and repeated string literals fcheck found. Decide which are real duplication worth removing; for each, name the files involved and the shared helper, widget or constant to extract.';

  /// The `Below are the largest classes, the most coupled files and the layer violations fcheck found, with the source of the largest classes. Check them against the SOLID principles: single responsibility, open/closed, Liskov substitution, interface segregation and dependency inversion. For each violation, name the principle, the file and class, and the change that fixes it.` text.
  static const String aiReviewSolid =
      'Below are the largest classes, the most coupled files and the layer violations fcheck found, with the source of the largest classes. Check them against the SOLID principles: single responsibility, open/closed, Liskov substitution, interface segregation and dependency inversion. For each violation, name the principle, the file and class, and the change that fixes it.';

  /// The `Fix the cause of these errors from …` text: the request Fix
  /// Errors sends the AI, before the errors.
  static String aiFixErrorsRequest(String source) =>
      'Fix the cause of these errors from $source in the project\'s code. '
      'Find where each comes from in the stack trace, read that code, and '
      'change what is wrong, not the test checking it unless the test is '
      'wrong.';

  /// The system prompt of the AI writing a coverage gap's test.
  static const String aiCoverageTestSystem =
      'You write Flutter/Dart tests. First decide which of the lines marked as not run a test can run: running some of them is enough, so leave out those that are hard to reach. Only when no input or state of the public API reaches any of them, for instance because only a failing operating system call does or a check before them rules it out, reply at once with one line, CANNOT: and the reason, and nothing else; a long setup or a type not shown is no such reason. Otherwise reply with one ```dart block and nothing else: a complete test file with its imports and a main() holding only the new tests, one to three of them, short. Each test runs lines marked as not run through the public API and checks their outcome with expect. Check the exact result: the values, the state or the content the code produces from meaningful input, so that breaking the code fails the test; never only that something is not empty, not null, of a type, or starts with some bytes. When the code saves and restores, or encodes and decodes, write one round trip on real content and compare what comes back. Declare every type explicitly when the existing code does. Name each test after the behavior, not after the function. Code adds your tests to the project\'s test file, so do not repeat its tests. Never start a process, change file permissions, loop until something happens, sleep, skip a test, use the network or depend on timing. Test a widget or a dialog by pumping it as the existing tests do, then tapping what runs the line. A plugin, such as the one opening a link, answers in a test through its channel: set its handler with tester.binding.defaultBinaryMessenger.setMockMethodCallHandler, remove it with addTearDown, and check the calls it got. Use fakes written in the file, not packages the test file does not import. Private names (starting with _) cannot be used from a test: go through the public code calling them.';

  /// The request for a test running the lines ending with [mark] in
  /// [code], the declaration [name] of the file at [path], imported as
  /// [libraryUri], with the project's [types] it uses and the [tests]
  /// already in [testPath]; private code is reached through [entries],
  /// and the lines of [others], in the same file, are worth running too;
  /// [examples] are the project's tests using the same code.
  static String aiCoverageTestRequest({
    required String name,
    required String path,
    required String libraryUri,
    required String code,
    required String types,
    required String testPath,
    required String tests,
    required String mark,
    required List<String> entries,
    required List<String> others,
    required String examples,
  }) =>
      'Write tests running the lines of `$name` ending with "$mark".'
      '${entries.isEmpty ? '' : ' It is private: never name it, call ${entries.join(' or ')}, which reaches it.'}'
      '${others.isEmpty ? '' : ' The same tests should also run those of ${others.map((other) => '`$other`').join(', ')} when they can.'}\n\n'
      '$path, imported as \'$libraryUri\':\n```dart\n$code\n```\n\n'
      '${types.isEmpty ? '' : 'The project\'s types it uses, without their bodies:\n```dart\n$types\n```\n\n'}'
      '${examples.isEmpty ? '' : 'Tests of this project using the same code, to copy how they build it:\n```dart\n$examples\n```\n\n'}'
      '$testPath as it is, for its style and helpers:\n```dart\n$tests\n```';

  /// Asks for the test again, after [problem].
  static String aiCoverageTestRetry(String problem) =>
      '$problem\n\nReply with the whole corrected test file. When an expect '
      'was wrong about what the code does, read the code again and expect '
      'what it does; keep the setup simple.';

  /// Told when a test fails, with the [log] of its run.
  static String aiTestFails(String log) => 'The test fails:\n$log';

  /// Told when a test does not compile, with its [errors].
  static String aiTestDoesNotCompile(String errors) =>
      'The test does not compile: $errors';

  /// Told when `dart analyze` finds [problems] in a test.
  static String aiTestHasLints(String problems) =>
      'The project\'s analyzer finds problems in the test:\n$problems';

  /// Told when a test still passes after each of [changes] to the code.
  static String aiTestMisses(
    Iterable<({int line, String before, String after})> changes,
  ) =>
      'The test passes, but still passes when the code is broken this way:\n'
      '${changes.map((change) => '- line ${change.line}: `${change.before}` changed to `${change.after}`').join('\n')}\n'
      'A check there can never fail, or is missing. Check what that code '
      'changes, by the exact names and values the project uses, never '
      'guessed ones, and keep the other checks.';

  /// Told when a reply was cut at its longest, before its test file ended.
  static const String aiTestIsCut =
      'The reply was too long and got cut before its end: write one test '
      'only, for the line easiest to run, with the shortest setup.';

  /// Told when a reply holds no test file.
  static const String aiTestHasNoMain =
      'The reply has no Dart test file with a main().';

  /// Told when a test file declares no test.
  static const String aiTestHasNoTest =
      'The file calls neither test nor '
      'testWidgets.';

  /// Told when a test checks nothing.
  static const String aiTestChecksNothing =
      'A test checks nothing: each needs an expect on what the code did.';

  /// Told when a test starts a process.
  static const String aiTestStartsProcess =
      'The test starts a process: a test must run on its own, in process.';

  /// Told when a test loops or blocks.
  static const String aiTestLoops =
      'The test loops, sleeps or exits: it must wait on futures only.';

  /// Told when a test is skipped.
  static const String aiTestSkips = 'A test is skipped: each must run.';

  /// Told when a test leaves files behind.
  static const String aiTestLeavesFiles =
      'The test makes a temporary folder and never deletes it: delete it '
      'with addTearDown.';

  /// Told when a test had to be stopped.
  static const String aiTestNeverEnds = 'The test never ended and was stopped.';

  /// Told when a test runs none of the lines ending with [mark].
  static String aiTestRunsNoLine(String mark) =>
      'The test passes but runs none of the lines ending with "$mark": '
      'find the input or state that reaches them.';

  /// The `No answer: the AI repeated itself. Ask again, or narrow the question.` text.
  static const String aiRepeatedNoAnswer =
      'No answer: the AI repeated itself. Ask again, or narrow the question.';

  /// The `No answer: the AI stopped before finding one. Ask again, or narrow the question.` text.
  static const String aiStoppedNoAnswer =
      'No answer: the AI stopped before finding one. Ask again, or narrow the question.';

  /// The action downloading an Ollama model.
  static const String downloadModel = 'Download Model';

  /// The AI's reply when the model answered nothing.
  static const String aiNoSuggestion = 'No suggestion available';

  /// The AI's note that a model can't edit files, after its name.
  static const String aiCannotCallTools =
      " can't call tools, so it can only suggest changes. "
      'Pick one of the models under the prompt to let it edit files.';

  /// The AI's progress note while fCheck analyzes the project.
  static const String aiAnalyzingProject =
      '🔍 ${AppStrings.analyzingProjectWithFCheck}';

  /// The `: the model may be too large for the memory free, or the prompt too long` text.
  static const String aiSlowHint =
      ': the model may be too large for the memory free, or the prompt too long';

  /// The `This Flutter/Dart build failed. Find the root cause of each error and show the code changes that fix it, naming the file each change belongs to.` text.
  static const String aiFixBuildInstruction =
      'This Flutter/Dart build failed. Find the root cause of each error and show the code changes that fix it, naming the file each change belongs to.';

  /// The `You are a Flutter/Dart expert answering questions. Answer directly and concisely. Only when the question is about this project's code, look it up first with the tools you are given, which read it; never change files. For a question about the whole project, list its folders first, then search for words taken from the question or from the names you listed, never words you guess. Finish with the answer itself, never a plan or what you will do next. State only what you checked in the files, and never think aloud or correct yourself in the answer. Earlier messages may be out of date: before saying what the project contains, look it up with the tools, and never report changes made in earlier turns as if they were made now. Paths are relative to the project root.` text.
  static const String aiAnswerSystem =
      'You are a Flutter/Dart expert answering questions. Answer directly and concisely. Only when the question is about this project\'s code, look it up first with the tools you are given, which read it; never change files. For a question about the whole project, list its folders first, then search for words taken from the question or from the names you listed, never words you guess. Finish with the answer itself, never a plan or what you will do next. State only what you checked in the files, and never think aloud or correct yourself in the answer. Earlier messages may be out of date: before saying what the project contains, look it up with the tools, and never report changes made in earlier turns as if they were made now. Paths are relative to the project root.';

  /// The `Your reply was empty: answer the question now from what the tools returned.` text.
  static const String aiEmptyReply =
      'Your reply was empty: answer the question now from what the tools returned.';

  /// The `You are out of steps: answer the question now from the files you have read. Call no more tools, and claim nothing about files you did not read.` text.
  static const String aiOutOfSteps =
      'You are out of steps: answer the question now from the files you have read. Call no more tools, and claim nothing about files you did not read.';

  /// The system prompt of the AI's Fix Build: it edits the project until
  /// the build succeeds, and changes nothing when the cause lies outside
  /// the project's files, saying what the user must do instead.
  static const String aiFixBuildSystem =
      'You fix broken Flutter/Dart builds by editing the project with the tools you are given. Read each file before you change it, make the smallest change that fixes the root cause, then call check_build. Repeat until the build succeeds, then reply with a short summary of what you changed. When the cause lies outside the project\'s files, such as a signing certificate, an account, a missing tool or the network, change no file: reply with what the user must do. Paths are relative to the project root.';

  /// What the AI's Fix Build is told when the errors come from the
  /// platform project in [folder], such as `macos`, not from Dart code.
  static String aiBuildErrorsIn(String folder) =>
      'These errors come from the $folder platform project, not from Dart '
      'code: look for their cause in $folder/.\n\n';

  /// What the AI's Fix Build is asked: the [errors], each with its line of
  /// code.
  static String aiBuildErrors(String errors) => 'Build errors:\n$errors';

  /// What the AI is told FIDE's code fixed of a build's errors, a line of
  /// [repaired] each.
  static String aiAlreadyRepaired(List<String> repaired) =>
      'FIDE already fixed these, do not redo them:\n${_listed(repaired)}';

  /// What the AI's Fix Build reads of what changed since the last commit,
  /// [diff], which most often broke it.
  static String aiChangedSinceCommit(String diff) =>
      'Changed since the last commit, most likely the cause:\n'
      '```diff\n$diff\n```';

  /// The AI panel's reply, written by code, to Fix Build on errors code
  /// fixed, a line of [repaired] each.
  static String aiBuildRepairedByCode(List<String> repaired) =>
      'It builds again. FIDE fixed it by code, with no AI:\n\n'
      '${_listed(repaired)}';

  /// The AI panel's reply, its start written by code, to a Fix Build that
  /// left the same errors: the [files] put back as they were, then the
  /// model's own [reply].
  static String aiEditsPutBack(List<String> files, String reply) => [
    'The build still fails with the same errors, so FIDE put back what the '
        'AI had changed: ${files.map((file) => '`$file`').join(', ')}.',
    if (reply.trim().isNotEmpty) 'What the AI said:\n\n$reply',
  ].join('\n\n');

  /// The AI panel's reply, written by code, to a request to fix the
  /// problems of a project that has none of them.
  static const String aiNoProblemLeft =
      'There is nothing to fix: dart analyze finds none.';

  /// What FIDE's code did of a request to fix the project's problems, a
  /// line of [done] each: told to the user, or to the AI fixing the rest.
  static String aiProblemsFixedByCode(List<String> done) =>
      'FIDE fixed by code, with no AI:\n\n${_listed(done)}';

  /// What the AI is told of the problems FIDE's code left, [listed], which
  /// need judgment.
  static String aiProblemsLeft(String listed) =>
      'Fix the problems left, reading the code of each:\n$listed';

  /// [lines] as a Markdown list.
  static String _listed(List<String> lines) =>
      lines.map((line) => '- $line').join('\n');

  /// The AI panel's reply, written by code, to Fix Build on a failure
  /// whose cause code knows and fixes: its [reason], then the console's
  /// fix button [fix] to press.
  static String aiBuildFixedByCode(String reason, String fix) =>
      '$reason No code change fixes that: press $fix above the build\'s '
      'output, which does it.';

  /// The `Checks the project for compile errors and returns them, or says the build succeeded.` text.
  static const String checkBuildTool =
      'Checks the project for compile errors and returns them, or says the build succeeded.';

  /// The `Name of a class, function, method or field, or Type.member` text:
  /// the declaration a tool takes.
  static const String toolDeclarationParameter =
      'Name of a class, function, method or field, or Type.member';

  /// The `File relative to the project root` text.
  static const String toolPathParameter = 'File relative to the project root';

  /// The `Finds the lines of the project files holding a text, whatever its case, as path:line: text. Plain text, not a pattern. Faster than reading files to find where something is.` text.
  static const String searchTool =
      'Finds the lines of the project files holding a text, whatever its case, as path:line: text. Plain text, not a pattern. Faster than reading files to find where something is.';

  /// The `Project folder to run it in, such as ios; the root by default` text.
  static const String toolFolderParameter =
      'Project folder to run it in, such as ios; the root by default';

  /// The `Renames or moves a project file or folder, and points every import, export and part naming a Dart file it moves at its new path, in lib and test alike. Use it to rename a file: never write a copy, and never edit those imports yourself.` text.
  static const String renameFileTool =
      'Renames or moves a project file or folder, and points every import, export and part naming a Dart file it moves at its new path, in lib and test alike. Use it to rename a file: never write a copy, and never edit those imports yourself.';

  /// The `Renames a class, function, method, field or variable …` text.
  static const String renameSymbolTool =
      'Renames a class, enum, function, method, field or variable and every use of it across lib and test, resolved by the Dart analyzer, checked to compile: one call does the whole rename, so never use replace_in_file for it, nor read the files first. Not for files: use rename_file.';

  /// The `Replaces text that occurs exactly once in a project file, or every occurrence with replace_all. Prefer it to write_file for small fixes. Answers with the lines it changed.` text.
  static const String replaceInFileTool =
      'Replaces text that occurs exactly once in a project file, or every occurrence with replace_all. Prefer it to write_file for small fixes. Answers with the lines it changed.';

  /// The `Tells how much of a package the project uses: …` text.
  static const String packageUsageTool =
      'Tells how much of a package the project uses: the files importing it, the names they use and where, and how many of the package\'s lines those names reach. Use it for any question about how much a package is used, or whether it could be replaced or rewritten.';

  /// The `Tells where the project's Dart code declares a name: …` text.
  static const String findDeclarationTool =
      'Tells where the project\'s Dart code declares a name: each file and lines of its declaration, what it is and its first line. Use it to find where a class, function or member is defined; search finds every file using it instead.';

  /// The `Reads every declaration of the project's Dart code: …` text.
  static const String projectDeclarationsTool =
      'Reads every declaration of the project\'s Dart code at once: how many of a kind there are, then those with the longest names and those with the most lines, each with its file and line. Use it for any question about the code as a whole, such as the longest function name, the biggest class or how many widgets there are, instead of reading files one by one.';

  /// The `Lists the declarations of a Dart file: …` text.
  static const String outlineFileTool =
      'Lists the declarations of a Dart file: its classes, functions and their members, each with the lines it spans. Call it before reading a long file, then read only the part you need with read_file and start_line.';

  /// The `Lists where the project uses a declaration: …` text.
  static const String findReferencesTool =
      'Lists where the project uses a class, function, method or field, resolved by the Dart analyzer: each use with its file, line and the declaration holding it. Use it for who calls or uses something, what a change to it would affect, or whether it is used at all; search matches text instead, other names alike.';

  /// The `Lists what dart analyze finds in a file or folder: …` text.
  static const String diagnosticsTool =
      'Lists what dart analyze finds in a project file or folder: its errors, warnings and lints, each with its line and code. Use it for what is wrong with some code or why it does not compile.';

  /// The `Tells what changed in a file or folder: …` text.
  static const String gitChangesTool =
      'Tells what changed in a project file or folder: its last commits, the files changed since the last commit, and their diff. Use it for what was changed recently, what a change did, or why something broke since it last worked.';

  /// The `Runs flutter test on a test file or folder: …` text.
  static const String runTestsTool =
      'Runs flutter test on a test file or folder and returns whether the tests pass, or each failure with its stack trace. Use it when the request is about tests or behavior, to check the change works, not only compiles.';

  /// What the `project_findings` tool does.
  static const String projectFindingsTool =
      'Lists the problems FIDE\'s analyses find in the whole project, each with its places and the quick fix FIDE has for it: typos, dead code, duplicated code, hardcoded text, missing translations, colors hard to read, outdated packages, code no test runs. Call it first, and once, for any such question: it has checked every file, so never search or read files to find them yourself.';

  /// What the `file_dependencies` tool does.
  static const String fileDependenciesTool =
      'Lists what a Dart file of the project imports, every file depending on it, directly and through other files, and the tests reaching it. Use it for which files import or depend on a file, what a change to it or its removal would affect, or which tests cover it; search finds only the direct imports.';

  /// The `Dart file relative to the project root` text.
  static const String toolDartFileParameter =
      'Dart file relative to the project root';

  /// The error of a [path] that is no Dart file of the project.
  static String noDartFileAt(String path) =>
      'No Dart file of the project at $path: find its path with list_files '
      'or search.';

  /// Heads the files a file imports.
  static const String filesItImports = 'Imports';

  /// Heads the files importing a file.
  static const String filesImportingIt = 'Imported by';

  /// Heads the files depending on a file through others.
  static const String filesReachingIt = 'Depending on it through those';

  /// Heads the tests depending on a file.
  static const String testsReachingIt = 'Tests reaching it';

  /// An empty list of files.
  static const String noFile = 'none';

  /// What the `fix_spelling` tool does.
  static const String fixSpellingTool =
      'Corrects a misspelled word everywhere in the project at once: in the names of its code, whatever their case, its comments and its text, in every file of lib and test. Call it once for each word project_findings lists as misspelled, never edit the files for it.';

  /// The word `fix_spelling` corrects.
  static const String misspelledWordParameter =
      'The misspelled word alone, as project_findings lists it';

  /// The right spelling `fix_spelling` writes.
  static const String correctionParameter = 'The word spelled right';

  /// The error of [written], which `fix_spelling` can't take for one word.
  static String notOneWord(String written) =>
      '"$written" is not one word: give the misspelled word alone, such as '
      'recieve, not the name or the sentence holding it.';

  /// What `fix_spelling` answers for a [word] no file it may change holds.
  static String wordNotFound(String word) =>
      'No file holds "$word" as a word FIDE can correct: names of packages '
      'and of the SDK stay as they are.';

  /// What the `add_platform` tool does.
  static const String addPlatformTool =
      'Adds a platform to the app at once: its whole native project, as flutter create makes it. Never write its files yourself.';

  /// What the `remove_platform` tool does.
  static const String removePlatformTool =
      'Removes a platform from the app at once: its folder and all it holds. Never delete its files yourself.';

  /// The platform `add_platform` and `remove_platform` take, one of
  /// [platforms].
  static String platformParameter(String platforms) => 'One of $platforms';

  /// The error of [written], which is none of [platforms].
  static String unknownPlatform(String written, String platforms) =>
      '"$written" is no platform: give one of $platforms.';

  /// What a platform's tool answers once it did what [outcome] says.
  static String platformChanged(String outcome) =>
      '$outcome. Nothing else needs to change.';

  /// Why `remove_platform` leaves [platform]: [lost] tells what no Git
  /// change brings back.
  static String platformKept(String platform, String lost) =>
      '$platform was not removed. $lost\n${RunStrings.removePlatform} in the '
      'Run & Debug tab removes it once the user confirms.';

  /// What `fix_spelling` did: [word] corrected to [correction] in [files],
  /// such as `3 files`, then listed.
  static String correctedSpelling(
    String word,
    String correction,
    String files,
  ) => 'Corrected "$word" to "$correction" everywhere, in $files:';

  /// The kind of problems `project_findings` takes, listing [kinds].
  static String findingKindParameter(String kinds) =>
      'The kind of problems to list, one of: $kinds';

  /// What `project_findings` lists for every kind.
  static const String findingsOfAll = 'every kind, a few of each';

  /// What `project_findings` lists for `spelling`.
  static const String findingsOfSpelling = 'typos: words no dictionary knows';

  /// What `project_findings` lists for `dead_code`.
  static const String findingsOfDeadCode = 'code and parameters nothing uses';

  /// What `project_findings` lists for `duplicate_code`.
  static const String findingsOfDuplicateCode = 'code written twice';

  /// What `project_findings` lists for `strings`.
  static const String findingsOfStrings =
      'hardcoded text and missing translations';

  /// What `project_findings` lists for `layers`.
  static const String findingsOfLayers =
      'imports against the layers and import cycles';

  /// What `project_findings` lists for `secrets`.
  static const String findingsOfSecrets =
      'keys and passwords written in the code';

  /// What `project_findings` lists for `contrast`.
  static const String findingsOfContrast =
      'text and icons too close to their background to read';

  /// What `project_findings` lists for `packages`.
  static const String findingsOfPackages =
      'packages outdated, discontinued or unused';

  /// What `project_findings` lists for `coverage`.
  static const String findingsOfCoverage = 'code no test runs';

  /// What `project_findings` lists for `code_style`.
  static const String findingsOfCodeStyle =
      'magic numbers, missing documentation, members out of order, files too '
      'long';

  /// The error of a kind of problems `project_findings` doesn't know,
  /// [written], listing the [kinds] it does.
  static String unknownFindingKind(String written, String kinds) =>
      'Unknown kind "$written": use one of $kinds.';

  /// What `project_findings` answers when FIDE's analyses find nothing
  /// [about] a kind, such as `code nothing uses`.
  static String noFindings(String about) =>
      'FIDE checked the whole project and found none ($about).';

  /// Heads what `project_findings` lists.
  static const String findingsHeading =
      'FIDE checked the whole project and found:';

  /// Tells the FIDE quick fix [labels] fixing an issue `project_findings`
  /// lists, after its label.
  static String fixedByQuickFix(String labels) =>
      ', fixed by FIDE\'s quick fix $labels';

  /// Tells how to read the words `project_findings` lists for `spelling`.
  static const String spellingNote =
      '(These are words no dictionary knows: a typo is one misspelling an '
      'English word; names, brands and technical terms are right as they '
      'are.)';

  /// The `File or folder relative to the project root, or "." for the whole project` text.
  static const String toolScopeParameter =
      'File or folder relative to the project root, or "." for the whole project';

  /// The `Returns the content of a project file; a long one in parts, saying how to read on.` text.
  static const String readFileTool =
      'Returns the content of a project file; a long one in parts, saying how to read on.';

  /// Sending the AI prompt.
  static const String send = 'Send';

  /// Showing the AI's tools.
  static const String tools = 'Tools';

  /// Emptying the AI chat.
  static const String clearChat = 'Clear Chat';

  /// The AI panel's pick of what to do.
  static const String aiAction = 'Action';

  /// The AI panel with no conversation yet.
  static const String startConversation =
      'Start a conversation with the AI assistant';

  /// Shown while the AI works on a reply.
  static const String aiWorking = 'Working… Esc to stop';

  /// The `Ollama installed, {model} downloaded, and service started.` text, given its values.
  static String ollamaInstalledAndStarted(String model) =>
      'Ollama installed, $model downloaded, and service started.';

  /// The `Ollama started.` text.
  static const String ollamaStarted = 'Ollama started.';

  /// The `{model} downloaded.` text, given its values.
  static String modelDownloaded(String model) => '$model downloaded.';

  /// The `Switched to {askLabel}: say what to fix, e.g. "fix 1 and…` text, given its values.
  static String switchedToAskLabelSayWhatTo(String askLabel) =>
      'Switched to $askLabel: say what to fix, e.g. "fix 1 and 3", and '
      'the changes are made in the files.';

  /// The `FIDE gives the local model these tools, run by FIDE insid…` text.
  static const String fideGivesTheLocalModel =
      'FIDE gives the local model these tools, run by FIDE inside the '
      'project. FIDE runs no MCP server: nothing leaves the computer.';

  /// The `Questions and Changes` text.
  static const String questionsAndChanges = 'Questions and Changes';

  /// The `Changes Only` text.
  static const String changesOnly = 'Changes Only';

  /// The `Quick Fixes` text.
  static const String quickFixes = 'Quick Fixes';

  /// The `{fixLabel} ({fixName}): when the request says {topics}` text, given its values.
  static String fixLabelFixNameWhenTheRequestSays(
    String fixLabel,
    String fixName,
    String topics,
  ) => '$fixLabel ($fixName): when the request says $topics';

  /// The `{name} (optional): {about}` text, given its values.
  static String nameOptionalAbout(String name, String about) =>
      '$name (optional): $about';

  /// The `{shown} ({model} not available)` text, given its values.
  static String shownModelNotAvailable(String shown, String model) =>
      '$shown ($model not available)';

  /// The `Ollama is not installed.` text.
  static const String ollamaIsNotInstalled = 'Ollama is not installed.';

  /// The `Install Ollama` text.
  static const String installOllama = 'Install Ollama';

  /// The `Ollama is installed but not running.` text.
  static const String ollamaIsInstalledButNot =
      'Ollama is installed but not running.';

  /// The `Run Ollama` text.
  static const String runOllama = 'Run Ollama';

  /// The `start Ollama` text.
  static const String startOllama = 'start Ollama';

  /// The `Ollama is running but no model is downloaded.` text.
  static const String ollamaIsRunningButNo =
      'Ollama is running but no model is downloaded.';

  /// The `Ollama is ready to use!` text.
  static const String ollamaIsReadyToUse = 'Ollama is ready to use!';

  /// The `Ask me anything about your code…` text.
  static const String askMeAnythingAboutYour =
      'Ask me anything about your code…';

  /// The `Fix Build` text.
  static const String fixBuild = 'Fix Build';

  /// The `Send to fix the last failed build, or paste build errors…` text.
  static const String sendToFixTheLast =
      'Send to fix the last failed build, or paste build errors…';

  /// The `Send to review duplicated code, or add what to focus on…` text.
  static const String sendToReviewDuplicatedCode =
      'Send to review duplicated code, or add what to focus on…';

  /// The `Send to review the design against SOLID, or add what to f…` text.
  static const String sendToReviewTheDesign =
      'Send to review the design against SOLID, or add what to focus '
      'on…';

  /// The `MiMo 9B` text.
  static const String miMo9b = 'MiMo 9B';

  /// The `Qwen 3.8 27B` text.
  static const String qwen3827b = 'Qwen 3.8 27B';

  /// The `Setting up Ollama…` text.
  static const String settingUpOllama = 'Setting up Ollama…';

  /// The `Search Models…` text.
  static const String searchModels = 'Search Models…';

  /// The `Setting up {model}…` text, given its values.
  static String settingUpModel(String model) => 'Setting up $model…';

  /// The `Model name` text.
  static const String modelName = 'Model name';

  /// The `As ollama.com shows it, such as qwen3-coder:30b` text.
  static const String asOllamaComShowsIt =
      'As ollama.com shows it, such as qwen3-coder:30b';

  /// The `Download` text.
  static const String download = 'Download';

  /// The `"{input}" is not an Ollama model name` text, given its values.
  static String inputIsNotAnOllamaModel(String input) =>
      '"$input" is not an Ollama model name';

  /// The `{memory} GB+ RAM` text, given its values.
  static String memoryGbRam(int memory) => '$memory GB+ RAM';

  /// The `download {model} model` text, given its values.
  static String downloadModelModel(String model) => 'download $model model';

  /// The `Ollama` text.
  static const String ollama = 'Ollama';

  /// The `Make sure Ollama is installed and running on {ollamaHost}` text, given its values.
  static String makeSureOllamaIsInstalledAnd(String ollamaHost) =>
      'Make sure Ollama is installed and running on $ollamaHost';

  /// The `install Ollama` text.
  static const String installOllamaAction = 'install Ollama';

  /// The `D.R.Y. Review` text.
  static const String dRYReview = 'D.R.Y. Review';

  /// The `S.O.L.I.D. Review` text.
  static const String sOLID = 'S.O.L.I.D. Review';

  /// The `Qwen3 Coder 30B` text.
  static const String qwen3Coder30b = 'Qwen3 Coder 30B';

  /// The `Model` text.
  static const String model = 'Model';

  /// The `Please install Ollama manually from https://ollama.ai/dow…` text.
  static const String pleaseInstallOllamaManuallyFrom =
      'Please install Ollama manually from https://ollama.ai/download '
      'for Windows.';

  /// The `Unsupported platform. Please install Ollama manually.` text.
  static const String unsupportedPlatformPleaseInstallOllama =
      'Unsupported platform. Please install Ollama manually.';

  /// The `{service} answered {statusCode}: {errorIn}` text, given its values.
  static String serviceAnsweredStatusCodeErrorIn(
    String service,
    int statusCode,
    String errorIn,
  ) => '$service answered $statusCode: $errorIn';

  /// The `{service} gave no answer within {inSeconds} s{slowHint}.` text, given its values.
  static String serviceGaveNoAnswerWithinInSeconds(
    String service,
    int inSeconds,
    String slowHint,
  ) => '$service gave no answer within $inSeconds s$slowHint.';
}
