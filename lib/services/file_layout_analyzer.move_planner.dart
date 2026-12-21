part of 'file_layout_analyzer.dart';

/// Plans the moves [FileLayoutAnalyzer] finds in the project at
/// [projectPath]: blocks those writing a file that is there, or that
/// another move writes, and plans the others with the files they move
/// along, alone and all of a kind at once.
class _MovePlanner {
  /// Creates the planner of the project at [projectPath].
  const _MovePlanner(this.projectPath);

  /// The project's absolute path.
  final String projectPath;

  /// The dependencies between [libraries] and their parts, as fCheck's
  /// Layers check reads them: parts are files of the graph too.
  ImportGraph graphOf(Map<String, _Library> libraries, String? packageName) =>
      ImportGraph({
        for (final library in libraries.values) ...{
          library.relativePath: ImportGraph.dependenciesIn(
            library.relativePath,
            library.file.unit,
            packageName: packageName,
          ),
          for (final part in library.relativeParts) part: const <String>{},
        },
      });

  /// The parts of each of [libraries] that has any, by project-relative
  /// path.
  Map<String, List<String>> partsOf(Map<String, _Library> libraries) => {
    for (final library in libraries.values)
      if (library.parts.isNotEmpty) library.relativePath: library.relativeParts,
  };

  /// [moves], in the review's order, each blocked when a file it writes
  /// is there already or another move writes it too.
  List<FileMove> withBlockers(List<FileMove> moves) {
    final writers = <String, int>{};
    for (final move in moves) {
      for (final target in move.paths.values) {
        writers.update(target, (count) => count + 1, ifAbsent: () => 1);
      }
    }
    String? blockerOf(FileMove move) {
      for (final target in move.paths.values) {
        if (File(ProjectPaths(projectPath).absoluteOf(target)).existsSync()) {
          return AnalyzerStrings.targetAlreadyExists(target);
        }
        if (writers[target]! > 1) {
          return AnalyzerStrings.valueFilesWouldMoveToTarget(
            writers[target],
            target,
          );
        }
      }
      return null;
    }

    final ordered = [
      for (final category in FileLayoutReview.categories)
        ...moves.where((move) => move.category == category).toList()
          ..sort((a, b) => a.path.compareTo(b.path)),
    ];
    return [
      for (final move in ordered)
        FileMove(
          category: move.category,
          location: move.location,
          target: move.target,
          name: move.name,
          parts: move.parts,
          blocker: blockerOf(move),
        ),
    ];
  }

  /// [candidates], the review of the moves found, with each move that
  /// isn't blocked planned alone, and Move All planned for each kind.
  FileLayoutReview planned(FileLayoutReview candidates) {
    final movable = [
      for (final move in candidates.moves)
        if (move.blocker == null) move,
    ];
    final plans = Map.fromIterables(movable, candidates.planEach(movable));
    final planned = [
      for (final move in candidates.moves)
        if (plans[move] case final plan?) _planned(move, plan) else move,
    ];
    return FileLayoutReview(
      moves: planned,
      fileCount: candidates.fileCount,
      packageName: candidates.packageName,
      graph: candidates.graph,
      parts: candidates.parts,
      allPlans: {
        for (final category in FileLayoutReview.categories)
          if ([
                for (final move in planned)
                  if (move.category == category && move.canMove) move,
              ]
              case final moves when moves.isNotEmpty)
            category: candidates.planAll(moves),
      },
    );
  }

  /// [move] as [plan], its plan made alone, has it: with the files moved
  /// along, the Layers issues it fixes, or the one it would add.
  static FileMove _planned(FileMove move, FileLayoutPlan plan) => FileMove(
    category: move.category,
    location: move.location,
    target: move.target,
    name: move.name,
    parts: move.parts,
    along: plan.addedIssue == null ? plan.moves.skip(1).toList() : const [],
    fixedIssues: plan.fixedIssues,
    addedIssue: plan.addedIssue,
  );
}
