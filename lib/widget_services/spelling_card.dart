import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/action_outcome.dart';
import 'package:fide/models/file_extension.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/set_toggle.dart';
import 'package:fide/models/spelling_finding.dart';
import 'package:fide/models/spelling_report.dart';
import 'package:fide/models/spelling_sort.dart';
import 'package:fide/models/strings_view.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/planned_edits.dart';
import 'package:fide/providers/spelling_providers.dart';
import 'package:fide/services/cspell_words.dart';
import 'package:fide/services/spelling_ignores.dart';
import 'package:fide/widget_services/file_location_row.dart';
import 'package:fide/widget_services/planned_edit_task.dart';
import 'package:fide/widgets/badge_status.dart';
import 'package:fide/widgets/choice_buttons.dart';
import 'package:fide/widgets/compact_icon_button.dart';
import 'package:fide/widgets/compact_text_button.dart';
import 'package:fide/widgets/filter_field.dart';
import 'package:fide/widgets/header_actions.dart';
import 'package:fide/widgets/message_box.dart';
import 'package:fide/widgets/open_in_fide_button.dart';
import 'package:fide/widgets/section_list.dart';
import 'package:fide/widgets/section_panel.dart';
import 'package:fide/widgets/tree_branch.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:fide/models/project_paths.dart';

/// The places of each unknown word of `report` in the `sort` order, as
/// the Spelling card groups them, with what it tells of the report: the
/// words the app writes (`inApp`), its score and how many files hold an
/// unknown word.
typedef _WordPlaces = ({
  SpellingReport report,
  SpellingSort sort,
  List<MapEntry<String, List<SpellingFinding>>> places,
  Set<String> inApp,
  int score,
  int files,
});

/// The project's [spelling], alone in the Strings tab's Spelling view,
/// so without box nor title, which its sub tab already says: its score,
/// of the app's words alone, what users read, the count of unknown words
/// and the files they are in, a sort and a filter applied as it is typed
/// and Open Word List, then the unknown words in an App box and a Tests
/// box (the words only the tests write), each with Accept All and Ignore
/// of its words shown, each word with Fix Word, Accept Word to list it as right
/// in the project's cSpell word list ([CspellWords], shared with VS
/// Code), Ignore in Code to leave its places alone with an
/// `// ignore: fcheck_spelling` comment, as dummy data in a test is, and
/// a tap listing its places, each a click away, with Ignore in Code for
/// that place alone.
class SpellingCard extends ConsumerStatefulWidget {
  /// Creates the card showing [spelling].
  const SpellingCard(this.spelling, {super.key});

  /// The score and the words shown.
  final SpellingReport spelling;

  /// Lists [words] as right in the cSpell word list of the project at
  /// [rootPath], its unsaved edits kept, and checks the spelling again, as
  /// Accept Word does here and at the editor's caret, and Accept All here;
  /// returns how it went.
  static Future<ActionOutcome> acceptWords(
    WidgetRef ref,
    String rootPath,
    Iterable<String> words,
  ) async {
    final file = ref.read(cspellWordsProvider).target(rootPath);
    final outcome = await ref
        .read(plannedEditsProvider)
        .apply(
          () async => ref.read(cspellWordsProvider).added(rootPath, words),
          done: (_) => LocalizationStrings.acceptedWordsIn(
            words.length.count(AppStrings.wordNoun),
            ProjectPaths(rootPath).relativeOf(file),
          ),
        );
    ref.invalidate(spellingProvider);
    return outcome;
  }

  /// Lists [word] as right in the word list of the project at [rootPath],
  /// as Accept Word does wherever it is offered, telling only when that
  /// fails.
  static Future<void> acceptWord(
    BuildContext context,
    WidgetRef ref,
    String rootPath,
    String word,
  ) async {
    final outcome = await acceptWords(ref, rootPath, [word]);
    if (!outcome.succeeded && context.mounted) {
      MessageBox.showOutcome(context, outcome);
    }
  }

  @override
  ConsumerState<SpellingCard> createState() => _SpellingCardState();
}

/// The Spelling card's state: the sort and the filter the user picked,
/// and the words whose places are shown.
class _SpellingCardState extends ConsumerState<SpellingCard> {
  final Set<String> _expanded = {};
  final TextEditingController _filter = TextEditingController();
  SpellingSort _sort = SpellingSort.mostUsed;

  /// The places of each unknown word of [SpellingCard.spelling] in the
  /// [_sort] order, and what the card tells of the report, kept with the
  /// report and the sort they were worked out for, so the filter's
  /// keystrokes and the taps on a word don't go through every place
  /// again.
  _WordPlaces? _words;

  @override
  void initState() {
    super.initState();
    // The words shown follow the filter as it is typed
    _filter.addListener(_onFilterChanged);
  }

  @override
  void dispose() {
    _filter
      ..removeListener(_onFilterChanged)
      ..dispose();
    super.dispose();
  }

  /// Asks for the correct spelling of [word], [suggestion] given, and
  /// replaces every whole occurrence of it in the project's Dart files,
  /// their unsaved edits saved first, Cancel checked before writing.
  Future<void> _fix(String word, String? suggestion) async {
    final correct = await MessageBox.promptForText(
      context,
      title: LocalizationStrings.fixWord,
      labelText: LocalizationStrings.correctSpelling,
      hintText: LocalizationStrings.correctSpellingOf(word),
      confirmLabel: AppStrings.fix,
      initialText: suggestion ?? word,
    );
    final replacement = correct?.trim() ?? '';
    if (!mounted || replacement.isEmpty || replacement == word) return;
    final root = widget.spelling.rootPath;
    await PlannedEditTask.run(
      context,
      ref,
      title: LocalizationStrings.fixWord,
      step: LocalizationStrings.fixingWord(word),
      refreshed: spellingProvider,
      run: (task) => ref
          .read(plannedEditsProvider)
          .apply(
            task: task,
            () => ref.read(spellingFixerProvider).plan(root, word, replacement),
            done: (written) => LocalizationStrings.fixedWordIn(
              word,
              written.length.count(AppStrings.fileNoun),
            ),
          ),
    );
  }

  /// Writes the comment making the check skip each of [places] of
  /// [word] in its Dart file, their unsaved edits saved first, then checks
  /// the spelling again.
  Future<void> _ignore(String word, List<SpellingFinding> places) =>
      _ignoreWith(
        '"$word"',
        () => ref.read(spellingIgnorerProvider).plan([
          for (final place in places) place.location,
        ]),
      );

  /// Writes the files [plan] plans, ignoring [what] (a word, or how many),
  /// their unsaved edits saved first, after the user answers [question]
  /// when given, then checks the spelling again.
  Future<void> _ignoreWith(
    String what,
    Future<Map<String, String>> Function() plan, {
    String? question,
  }) => PlannedEditTask.run(
    context,
    ref,
    title: LocalizationStrings.ignoreInCode,
    refreshed: spellingProvider,
    run: (task) async {
      if (question != null &&
          !await task.confirm(
            question,
            confirmLabel: LocalizationStrings.ignore,
          )) {
        return null;
      }
      if (task.isCancelled) return null;
      task.report(LocalizationStrings.ignoring(what));
      return ref
          .read(plannedEditsProvider)
          .apply(
            task: task,
            plan,
            done: (written) => LocalizationStrings.ignoredIn(
              what,
              written.length.count(AppStrings.fileNoun),
            ),
          );
    },
  );

  /// Makes the check skip whole each Dart file holding the words
  /// [entries] lists, the words a box shows: the comment atop it, those
  /// skipping one of its lines dropped, after the user confirms in the
  /// task's dialog.
  Future<void> _ignoreAll(
    List<MapEntry<String, List<SpellingFinding>>> entries,
  ) {
    final places = [
      for (final entry in entries)
        for (final place in entry.value)
          if (_isIgnorable(place)) place.location,
    ];
    final files = {for (final place in places) place.path}.length;
    final words = entries.length.count(AppStrings.wordNoun);
    return _ignoreWith(
      words,
      () => ref.read(spellingIgnorerProvider).planFiles(places),
      question: LocalizationStrings.ignoreFilesQuestion(
        SpellingIgnores.comment,
        files.count(AppStrings.dartFileNoun),
        words,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final spelling = widget.spelling;
    final query = _filter.text.trim().toLowerCase();
    final words = _wordPlaces();
    final places = words.places
        .where((entry) => entry.key.contains(query))
        .toList();
    // Until it is read, the list a project without one gets
    final wordList =
        ref.watch(spellingWordListProvider(spelling.rootPath)).value ??
        (
          path: p.join(spelling.rootPath, CspellWords.newConfigName),
          line: null,
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.medium,
      children: [
        _actions(wordList, words.score),
        Text(
          _summary(wordList.path, words),
          style: AppTextStyle.secondary(context),
        ),
        FilterField(
          controller: _filter,
          hintText: LocalizationStrings.filterWords,
        ),
        ..._grouped(places, words.inApp),
      ],
    );
  }

  /// The [score], the sort and Open Word List, at [wordList] once it
  /// exists.
  Widget _actions(({String path, int? line}) wordList, int score) {
    final spelling = widget.spelling;
    return Row(
      spacing: AppSpacing.tiny,
      children: [
        BadgeStatus.score(score),
        const Spacer(),
        ChoiceButtons<SpellingSort>(
          values: SpellingSort.values,
          selected: _sort,
          icon: (sort) => Icon(
            sort == SpellingSort.mostUsed
                ? Icons.format_list_numbered
                : AppIcon.sort,
          ),
          label: (sort) => sort == SpellingSort.mostUsed
              ? LocalizationStrings.mostUsed
              : LocalizationStrings.aToZ,
          onSelected: (sort) => setState(() => _sort = sort),
        ),
        OpenInFideButton(
          path: wordList.line == null ? null : wordList.path,
          line: wordList.line,
          tooltip: wordList.line == null
              ? LocalizationStrings.noWordListYet(
                  ProjectPaths(spelling.rootPath).relativeOf(wordList.path),
                )
              : null,
        ),
      ],
    );
  }

  /// What the card found, its unknown [words], and what its actions do
  /// with the word list at [wordListPath].
  String _summary(String wordListPath, _WordPlaces words) {
    final spelling = widget.spelling;
    return LocalizationStrings.spellingSummary(
      unknown: words.places.length.count(AppStrings.unknownWordNoun),
      files: words.files.count(AppStrings.fileNoun),
      places: spelling.findings.length.count(AppStrings.placeNoun),
      distinct: spelling.distinctWords.count(AppStrings.distinctWordNoun),
      wordList: ProjectPaths(spelling.rootPath).relativeOf(wordListPath),
    );
  }

  /// Lists [words], the unknown words shown, as right in the project's
  /// word list, after the user confirms in the task's dialog.
  Future<void> _acceptAll(List<String> words) async {
    final root = widget.spelling.rootPath;
    final file = ProjectPaths(root)
        .relativeOf(ref.read(cspellWordsProvider).target(root));
    await PlannedEditTask.run(
      context,
      ref,
      title: LocalizationStrings.acceptAll,
      refreshed: spellingProvider,
      run: (task) async {
        final confirmed = await task.confirm(
          LocalizationStrings.acceptWordsQuestion(
            words.length.count(AppStrings.wordNoun),
            file,
          ),
          confirmLabel: LocalizationStrings.acceptAll,
        );
        if (!confirmed || task.isCancelled) return null;
        task.report(LocalizationStrings.writing(file));
        return SpellingCard.acceptWords(ref, root, words);
      },
    );
  }

  /// Shows the words matching the filter as it changes.
  void _onFilterChanged() => setState(() {});

  /// The boxes of the words [places] lists: the app's, written where
  /// users read them ([inApp]), then those only the tests hold, each with
  /// its count, Accept All and Ignore of its words shown, listing its
  /// words, and shown while it lists some.
  List<Widget> _grouped(
    List<MapEntry<String, List<SpellingFinding>>> places,
    Set<String> inApp,
  ) {
    final groups = [
      (
        LocalizationStrings.app,
        [
          for (final entry in places)
            if (inApp.contains(entry.key)) entry,
        ],
      ),
      (
        AppStrings.tests,
        [
          for (final entry in places)
            if (!inApp.contains(entry.key)) entry,
        ],
      ),
    ];
    return [
      for (final (title, entries) in groups)
        if (entries.isNotEmpty)
          SectionPanel(
            title: title,
            count: entries.length,
            isExpanded: true,
            rightWidget: _groupActions(entries),
            builder: (_) => SectionList([
              for (final MapEntry(key: word, value: found) in entries)
                _branchOf(word, found),
            ]),
          ),
    ];
  }

  /// Accept All and Ignore of the words [entries] lists, those a box
  /// shows; Ignore only while one of them is in a Dart file.
  Widget _groupActions(List<MapEntry<String, List<SpellingFinding>>> entries) =>
      HeaderActions(
        children: [
          CompactTextButton(
            icon: AppIcon.accept,
            label: LocalizationStrings.acceptAll,
            tooltip: LocalizationStrings.acceptWordsShown,
            onPressed: () =>
                _acceptAll([for (final entry in entries) entry.key]),
          ),
          CompactTextButton(
            icon: AppIcon.ignore,
            label: LocalizationStrings.ignore,
            tooltip: LocalizationStrings.ignoreFilesOfWordsShown,
            onPressed: entries.any((entry) => entry.value.any(_isIgnorable))
                ? () => _ignoreAll(entries)
                : null,
          ),
        ],
      );

  /// [word] and how often it is written, toggling the rows of its
  /// [places], with Fix Word, Accept Word and Ignore in Code, which each
  /// place in a Dart file offers too.
  Widget _branchOf(String word, List<SpellingFinding> places) {
    final root = widget.spelling.rootPath;
    final isExpanded = _expanded.contains(word);
    return TreeBranch.toggled(
      name: word,
      count: places.length,
      isExpanded: isExpanded,
      onToggle: () => setState(() => _expanded.toggle(word)),
      actions: [
        CompactIconButton(
          icon: AppIcon.fix,
          tooltip: LocalizationStrings.fixWord,
          onPressed: () => _fix(word, places.first.suggestion),
        ),
        CompactIconButton(
          icon: AppIcon.accept,
          tooltip: AppStrings.acceptWord,
          onPressed: () => SpellingCard.acceptWord(context, ref, root, word),
        ),
        if (places.any(_isIgnorable))
          _ignoreButton(() => _ignore(word, places)),
      ],
      children: () => [
        for (final place in places)
          FileLocationRow(
            path: place.location.path,
            line: place.location.line,
            rootPath: root,
            icon: StringsView.spelling.icon,
            actions: [
              if (_isIgnorable(place))
                _ignoreButton(() => _ignore(word, [place])),
            ],
          ),
      ],
    );
  }

  /// The Ignore in Code button, running [onPressed].
  static Widget _ignoreButton(VoidCallback onPressed) => CompactIconButton(
    icon: AppIcon.ignore,
    tooltip: LocalizationStrings.ignoreInCode,
    onPressed: onPressed,
  );

  /// Whether [place] is in a Dart file, where a comment can skip it.
  static bool _isIgnorable(SpellingFinding place) =>
      isDartPath(place.location.path);

  /// [_words], worked out again when the report or the sort changed.
  _WordPlaces _wordPlaces() {
    final spelling = widget.spelling;
    final kept = _words;
    final sameReport = kept != null && identical(kept.report, spelling);
    if (sameReport && kept.sort == _sort) return kept;
    return _words = (
      report: spelling,
      sort: _sort,
      places: _placesByWord(spelling.findings, _sort).entries.toList(),
      inApp: sameReport ? kept.inApp : spelling.appMisspelled.toSet(),
      score: sameReport ? kept.score : spelling.score,
      files: sameReport
          ? kept.files
          : {for (final f in spelling.findings) f.location.path}.length,
    );
  }

  /// The places of each unknown word, in the [sort] order.
  static Map<String, List<SpellingFinding>> _placesByWord(
    List<SpellingFinding> findings,
    SpellingSort sort,
  ) {
    final byWord = <String, List<SpellingFinding>>{};
    for (final finding in findings) {
      byWord.putIfAbsent(finding.word, () => []).add(finding);
    }
    final entries = byWord.entries.toList()
      ..sort(
        (a, b) => sort == SpellingSort.alphabetical
            ? a.key.compareTo(b.key)
            : b.value.length.compareTo(a.value.length),
      );
    return Map.fromEntries(entries);
  }
}
