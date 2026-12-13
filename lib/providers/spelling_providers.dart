import 'package:fide/providers/project_overview_providers.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/services/cspell_words.dart';
import 'package:fide/services/spelling_fixer.dart';
import 'package:fide/services/spelling_ignorer.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The project's cSpell word list Accept Word adds to: its [path],
/// absolute, and the 1-based [line] its words start at, null while the
/// file doesn't exist yet.
typedef SpellingWordList = ({String path, int? line});

/// Provides the [CspellWords] reading the project's word lists and
/// planning the words added to them.
final cspellWordsProvider = Provider<CspellWords>((_) => const CspellWords());

/// Provides the [SpellingFixer] behind Fix Word, reading the files as the
/// editor does.
final spellingFixerProvider = Provider<SpellingFixer>(
  (ref) => SpellingFixer(
    reader: ref.read(fileContentReaderProvider),
    config: ref.read(projectConfigReaderProvider),
  ),
);

/// Provides the [SpellingIgnorer] behind Ignore in Code, reading the
/// files as the editor does.
final spellingIgnorerProvider = Provider<SpellingIgnorer>(
  (ref) => SpellingIgnorer(reader: ref.read(fileContentReaderProvider)),
);

/// The word list of the project at the path given, read again with each
/// spelling check, as accepting a word checks again.
final spellingWordListProvider =
    FutureProvider.family<SpellingWordList, String>((ref, projectPath) async {
      ref.watch(spellingProvider);
      final words = ref.read(cspellWordsProvider);
      final path = words.target(projectPath);
      final reader = ref.read(fileContentReaderProvider);
      return (
        path: path,
        line: await reader.exists(path) ? words.lineIn(path) : null,
      );
    });
