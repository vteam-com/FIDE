import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/diagnostic/diagnostic.dart';
import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/data_keys.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/models/dead_code_removal.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/quick_fix.dart';
import 'package:fide/models/text_edit.dart';
import 'package:fide/models/text_offsets.dart';
import 'package:fide/models/unused_code.dart';
import 'package:fide/services/dead_declaration_cut.dart';
import 'package:fide/services/name_locator.dart';
import 'package:fide/services/resolved_units.dart';

part 'unused_code_finder.file_cutter.dart';
part 'unused_code_finder.use_finder.dart';

/// Finds the dead code `dart analyze` reports and `dart fix` leaves (the
/// codes [QuickFix.removeDeadCode] claims: a declaration nothing
/// references, a field or variable whose value nothing reads, a label
/// nothing jumps to, statements nothing reaches) and plans its removal by
/// code, on the project's kept resolution, so the analyzer's own
/// diagnostics tell what goes, exactly where.
abstract final class UnusedCodeFinder {
  /// The dead code the analyzer reports in the project at [projectPath],
  /// resolved by [units]: what code removes, and what it leaves, saying
  /// why.
  static Future<UnusedCode> findIn(
    ResolvedUnits units,
    String projectPath,
  ) async {
    final paths = ProjectPaths(projectPath);
    final codes = QuickFix.removeDeadCode.dartCodes;
    final removals = <DeadCodeRemoval>[];
    final kept = <String>[];
    for (final path in units.dartFilesUnder(paths.sourceDirs)) {
      final result = await units.unitOf(path);
      if (result == null) continue;
      final found = [
        for (final diagnostic in result.diagnostics)
          if (codes.contains(diagnostic.diagnosticCode.lowerCaseName))
            diagnostic,
      ];
      if (found.isEmpty) continue;
      final cutter = _FileCutter(
        result,
        paths.relativeOf(path),
        library: await _libraryOf(units, result),
      );
      removals.addAll(cutter.removalsOf(found, kept));
    }
    return UnusedCode(removals: removals, kept: kept);
  }

  /// Every file of [result]'s library resolved, [result] included, where
  /// a private name may be set.
  static Future<List<ResolvedUnitResult>> _libraryOf(
    ResolvedUnits units,
    ResolvedUnitResult result,
  ) async => [
    for (final fragment in result.libraryElement.fragments)
      if (fragment.source.fullName == result.path)
        result
      else
        ?await units.unitOf(fragment.source.fullName),
  ];
}
