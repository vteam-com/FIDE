import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:fide/constants/core_constants.dart';
import 'package:logging/logging.dart';
import 'package:path/path.dart' as p;

/// The places of the project's code a prompt quotes, written as a path and
/// lines (`lib/cart.dart:12-30`, `lib/cart.dart:12`): what the editor's
/// Ask AI puts in the prompt for the code selected, and what the user may
/// type. Code sends the model the lines quoted with the prompt, so it
/// reads them at once rather than calling `read_file` for them.
abstract final class PromptQuotes {
  static final Logger _logger = Logger('PromptQuotes');

  /// A quote: a file's path, relative, then its first line and its last.
  static final RegExp _quote = RegExp(
    r'(?<![\w./-])(?<path>[\w./-]+\.\w+):(?<first>\d+)(?:-(?<last>\d+))?\b',
  );

  /// The quote of [path] (relative to the project) from 1-based [first]
  /// to [last], one line written alone.
  static String of(String path, int first, int last) =>
      last > first ? '$path:$first-$last' : '$path:$first';

  /// [text] followed by the lines of each project file it quotes, at most
  /// [AppMetric.aiQuotesMax] quotes of [AppMetric.aiQuotedLinesMax] lines
  /// each, as `read_file` shows them, the project at [projectPath] read
  /// through [read]; [text] alone when it quotes none. A quote of a file
  /// outside the project, missing or unreadable is left out.
  static Future<String> withCode(
    String text,
    String projectPath,
    Future<String> Function(String path) read,
  ) async {
    final quoted = StringBuffer(text);
    final seen = <String>{};
    for (final match in _quote.allMatches(text)) {
      if (seen.length >= AppMetric.aiQuotesMax || !seen.add(match[0]!)) {
        continue;
      }
      final path = match.namedGroup('path')!;
      final file = p.normalize(p.join(projectPath, path));
      if (!p.isWithin(projectPath, file) || !File(file).existsSync()) {
        continue;
      }
      final first = int.parse(match.namedGroup('first')!);
      final last = int.tryParse(match.namedGroup('last') ?? '') ?? first;
      try {
        final lines = const LineSplitter().convert(await read(file));
        if (first < 1 || first > lines.length || last < first) continue;
        final end = min(
          min(last, lines.length),
          first + AppMetric.aiQuotedLinesMax - 1,
        );
        quoted
          ..writeln()
          ..writeln()
          ..writeln(lines.sublist(first - 1, end).join('\n'))
          ..write('[Lines $first to $end of ${lines.length} of $path.]');
      } on FileSystemException catch (e) {
        _logger.info('Quote of $path not read: $e');
      }
    }
    return quoted.toString();
  }
}
