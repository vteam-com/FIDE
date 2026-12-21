import 'dart:io';

import 'package:fcheck/fcheck.dart' as fcheck;
import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/dart_imports.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/models/hardcoded_string.dart';
import 'package:fide/models/quality_issues.dart';

/// Finds the hardcoded strings fCheck located that can still be rewritten
/// where they are, for the quick fixes that rewrite them.
class HardcodedStringFinder {
  const HardcodedStringFinder._();

  /// Reason for strings fCheck found without parsing their file.
  static const String unparsed = LocalizationStrings.inFilesThatDoNot;

  /// Reason for strings in `part of` files, which cannot import.
  static const String partFile = LocalizationStrings.inPartFiles;

  /// Reason for strings whose file changed since fCheck read it.
  static const String changedFile = LocalizationStrings.inFilesChangedSinceThe;

  /// Reason for strings the user did not select.
  static const String unchecked = LocalizationStrings.leftUnchecked;

  /// The strings in [metrics] that can be rewritten, in file order, the
  /// others located with their reason when parsed, and all others counted
  /// by reason; [reject] names a fix's own reason to leave a string, or
  /// returns null to keep it. Strings in part files are left unless
  /// [inPartFiles], for a fix adding its import to the part's library.
  static Future<
    ({
      List<HardcodedString> candidates,
      Map<HardcodedString, String> rejected,
      Map<String, int> skipped,
    })
  >
  find(
    fcheck.ProjectMetrics metrics, {
    required String? Function(HardcodedString) reject,
    bool inPartFiles = false,
  }) async {
    final skipped = <String, int>{};
    final sitesByFile = <String, Map<int, (int, fcheck.HardcodedStringSite)>>{};
    for (final issue in metrics.hardcodedStringIssues) {
      final site = issue.site;
      if (site == null) {
        count(skipped, unparsed);
        continue;
      }
      final path = metrics.absolutePathOf(issue.filePath);
      // Adjacent strings share one site
      (sitesByFile[path] ??= {})[site.offset] = (issue.lineNumber, site);
    }

    final candidates = <HardcodedString>[];
    final rejected = <HardcodedString, String>{};
    for (final MapEntry(key: path, value: sites) in sitesByFile.entries) {
      final content = await File(path).readAsString();
      final isPart = !inPartFiles && isPartFile(parseDart(content).unit);
      for (final (line, site) in sites.values) {
        final string = HardcodedString(path: path, line: line, site: site);
        final reason = isPart
            ? partFile
            : !isStringAt(content, site)
            ? changedFile
            : reject(string);
        if (reason == null) {
          candidates.add(string);
        } else {
          rejected[string] = reason;
          count(skipped, reason);
        }
      }
    }
    return (candidates: candidates, rejected: rejected, skipped: skipped);
  }

  /// The library file whose part is the file at [path], holding
  /// [content], named by a relative `part of` URI; [path] when it is no
  /// part, null when its library is named some other way.
  static String? libraryOf(String path, String content) {
    final unit = parseDart(content).unit;
    if (!isPartFile(unit)) return path;
    final uri = partOfUriIn(unit);
    return uri == null ? null : relativeFileOfUri(uri, from: path);
  }

  /// Adds [amount] to [reason] in [skipped].
  static void count(Map<String, int> skipped, String reason, [int amount = 1]) {
    skipped.update(reason, (sum) => sum + amount, ifAbsent: () => amount);
  }

  /// The [selected] strings of the [candidates] grouped by file, with the
  /// [skipped] counts plus the candidates left [unchecked].
  static ({Map<String, List<HardcodedString>> byFile, Map<String, int> skipped})
  selection(
    List<HardcodedString> candidates,
    Map<String, int> skipped,
    Iterable<HardcodedString> selected,
  ) {
    final counts = {...skipped};
    final chosen = selected.toSet();
    final uncheckedCount = candidates.length - chosen.length;
    if (uncheckedCount > 0) count(counts, unchecked, uncheckedCount);
    final byFile = <String, List<HardcodedString>>{};
    for (final string in chosen) {
      (byFile[string.path] ??= []).add(string);
    }
    return (byFile: byFile, skipped: counts);
  }

  /// Whether [content] still holds a string literal where [site] says.
  static bool isStringAt(String content, fcheck.HardcodedStringSite site) {
    final end = site.offset + site.length;
    if (end > content.length) return false;
    return RegExp(r'''^r?['"][\s\S]*['"]$''')
        .hasMatch(content.substring(site.offset, end));
  }
}
