import 'dart:io';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/spelling_finding.dart';
import 'package:fide/models/spelling_report.dart';
import 'package:fide/models/spelling_sort.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/editor_navigation.dart';
import 'package:fide/services/cspell_words.dart';
import 'package:fide/services/spelling_fixer.dart';
import 'package:fide/widget_services/file_action.dart';
import 'package:fide/widget_services/file_location_row.dart';
import 'package:fide/widgets/badge_status.dart';
import 'package:fide/widgets/blocking_task_dialog.dart';
import 'package:fide/widgets/choice_buttons.dart';
import 'package:fide/widgets/compact_icon_button.dart';
import 'package:fide/widgets/compact_text_button.dart';
import 'package:fide/widgets/filter_field.dart';
import 'package:fide/widgets/message_box.dart';
import 'package:fide/widgets/section_panel.dart';
import 'package:fide/widgets/tree_branch.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

/// The project's [spelling] on the Status screen and the Strings tab's
/// Spelling view: its
/// score, the count of unknown words and the files they are in, a sort and
/// a filter, Accept All and Open Word List, then each unknown word with
/// Fix Word, Accept Word to list it as right in the project's cSpell word
/// list ([CspellWords], shared with VS Code), and a tap listing its places,
/// each a click away.
class SpellingCard extends ConsumerStatefulWidget {
  /// Creates the card showing [spelling].
  const SpellingCard(this.spelling, {super.key, this.isExpanded = false});

  /// Whether the card starts open, as it does alone in its view.
  final bool isExpanded;

  /// The score and the words shown.
  final SpellingReport spelling;

  /// Lists [words] as right in the cSpell word list of the project at
  /// [rootPath] and checks the spelling again, as Accept Word does here
  /// and at the editor's caret, and Accept All here.
  static void acceptWords(
    WidgetRef ref,
    String rootPath,
    Iterable<String> words,
  ) {
    CspellWords.add(rootPath, words);
    ref.invalidate(spellingProvider);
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

  @override
  void dispose() {
    _filter.dispose();
    super.dispose();
  }

  /// Asks for the correct spelling of [word], [suggestion] given, and
  /// replaces every whole occurrence of it in the project's Dart files,
  /// the files written one at a time with Cancel checked before each.
  Future<void> _fix(String word, String? suggestion) async {
    final correct = await MessageBox.promptForText(
      context,
      title: 'Fix Word',
      labelText: 'Correct spelling',
      hintText: 'Correct spelling of $word',
      confirmLabel: AppStrings.fix,
      initialText: suggestion ?? word,
    );
    final replacement = correct?.trim() ?? '';
    if (!mounted || replacement.isEmpty || replacement == word) return;
    final root = widget.spelling.rootPath;
    final written = await BlockingTaskDialog.run<List<String>>(
      context,
      title: 'Fix Word',
      step: 'Fixing "$word"…',
      run: (task) async {
        final changed = const SpellingFixer().plan(root, word, replacement);
        final done = <String>[];
        for (final entry in changed.entries) {
          if (task.isCancelled) break;
          task.report('Writing ${p.relative(entry.key, from: root)}…');
          File(entry.key).writeAsStringSync(entry.value);
          done.add(entry.key);
        }
        return done;
      },
    );
    if (written.isNotEmpty) {
      await ref.read(openDocumentsProvider.notifier).reloadWritten(written);
    }
    ref.invalidate(spellingProvider);
    if (!mounted) return;
    MessageBox.showSuccess(
      context,
      written.isEmpty
          ? 'Nothing was changed'
          : 'Fixed "$word" in ${written.length} files',
    );
  }

  @override
  Widget build(BuildContext context) {
    final spelling = widget.spelling;
    final query = _filter.text.trim().toLowerCase();
    final places = _placesByWord(
      spelling.findings,
      _sort,
    ).entries.where((entry) => entry.key.contains(query)).toList();
    final wordList = CspellWords.target(spelling.rootPath);
    final hasWordList = File(wordList).existsSync();
    final files = {for (final f in spelling.findings) f.path}.length;
    return SectionPanel(
      title: 'Spelling',
      isExpanded: widget.isExpanded,
      icon: Icons.spellcheck,
      count: spelling.misspelled.length,
      rightWidget: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.tiny,
        children: [
          BadgeStatus.score(spelling.score),
          ChoiceButtons<SpellingSort>(
            values: SpellingSort.values,
            selected: _sort,
            icon: (sort) => Icon(
              sort == SpellingSort.mostUsed
                  ? Icons.format_list_numbered
                  : Icons.sort_by_alpha,
            ),
            label: (sort) =>
                sort == SpellingSort.mostUsed ? 'Most Used' : 'A to Z',
            onSelected: (sort) => setState(() => _sort = sort),
          ),
          CompactTextButton(
            icon: Icons.done_all,
            label: AppStrings.acceptAll,
            tooltip: 'Lists the words shown as right',
            onPressed: places.isEmpty
                ? null
                : () => _acceptAll([for (final entry in places) entry.key]),
          ),
          CompactIconButton(
            icon: FileAction.open.icon,
            tooltip: hasWordList
                ? 'Open Word List: '
                      '${p.relative(wordList, from: spelling.rootPath)}'
                : 'No word list yet: Accept creates '
                      '${p.relative(wordList, from: spelling.rootPath)}',
            onPressed: hasWordList
                ? () => openFileAtLine(
                    ref,
                    wordList,
                    CspellWords.lineIn(wordList),
                  )
                : null,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.tiny,
        children: [
          Text(
            '${spelling.misspelled.length} unknown words in $files files, '
            '${spelling.findings.length} places, of ${spelling.distinctWords} '
            'distinct words checked. Tap a word to list its places; Fix Word '
            'replaces it everywhere, Accept lists a right word in '
            '${p.relative(wordList, from: spelling.rootPath)}, which VS '
            "Code's spell checker reads too.",
            style: AppTextStyle.secondary(context),
          ),
          FilterField(controller: _filter, hintText: 'Filter words…'),
          ConstrainedBox(
            constraints: const BoxConstraints(
              maxHeight: AppSize.sectionListMaxHeight,
            ),
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final MapEntry(key: word, value: found) in places)
                  _branchOf(word, found),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Lists [words], the unknown words shown, as right in the project's
  /// word list, after the user confirms in the task's dialog.
  Future<void> _acceptAll(List<String> words) async {
    final root = widget.spelling.rootPath;
    final file = p.relative(CspellWords.target(root), from: root);
    final accepted = await BlockingTaskDialog.run<bool>(
      context,
      title: AppStrings.acceptAll,
      step: 'Planning…',
      run: (task) async {
        final confirmed = await task.confirm(
          'Adds the ${words.length.count('word')} shown to the word list '
          "in $file, shared with VS Code's spell checker.",
          confirmLabel: AppStrings.acceptAll,
        );
        if (!confirmed || task.isCancelled) return false;
        task.report('Writing $file…');
        SpellingCard.acceptWords(ref, root, words);
        return true;
      },
    );
    if (!accepted || !mounted) return;
    MessageBox.showSuccess(
      context,
      'Accepted ${words.length.count('word')} in $file',
    );
  }

  /// [word] and how often it is written, toggling the rows of its
  /// [places], with Fix Word and Accept Word.
  Widget _branchOf(String word, List<SpellingFinding> places) {
    final root = widget.spelling.rootPath;
    final isExpanded = _expanded.contains(word);
    return TreeBranch.toggled(
      name: '$word (${places.length})',
      isExpanded: isExpanded,
      onToggle: () => setState(
        () => isExpanded ? _expanded.remove(word) : _expanded.add(word),
      ),
      actions: [
        CompactIconButton(
          icon: Icons.edit,
          tooltip: 'Fix Word',
          onPressed: () => _fix(word, places.first.suggestion),
        ),
        CompactIconButton(
          icon: Icons.check,
          tooltip: AppStrings.acceptWord,
          onPressed: () => SpellingCard.acceptWords(ref, root, [word]),
        ),
      ],
      children: [
        for (final place in places)
          FileLocationRow(
            name: p.relative(place.path, from: root),
            path: place.path,
            line: place.line,
            rootPath: root,
            icon: Icons.spellcheck,
          ),
      ],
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
