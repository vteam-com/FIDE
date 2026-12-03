import 'dart:math' as math;

/// Gives each vertical run of the architecture graph's edges a lane, as
/// fCheck's diagrams route their edges, so no two runs in a lane overlap
/// and every vertical line reads alone.
///
/// Runs are placed shortest first, each in the innermost lane free over
/// its whole span, ends included: two edges never share a vertical line,
/// even at one point, and short edges stay close to the boxes they link.
class ArchitectureLanes {
  const ArchitectureLanes._();

  /// The lane of each of [runs], each a vertical span from one y to
  /// another, in [runs]' order: 0 for the innermost lane.
  static List<int> assign(List<(double, double)> runs) {
    final order = List.generate(runs.length, (index) => index)
      ..sort((a, b) {
        final bySpan = _span(runs[a]).compareTo(_span(runs[b]));
        return bySpan != 0 ? bySpan : a.compareTo(b);
      });
    final taken = <List<(double, double)>>[];
    final lanes = List.filled(runs.length, 0);
    for (final index in order) {
      final (start, end) = runs[index];
      final run = (math.min(start, end), math.max(start, end));
      var lane = taken.indexWhere(
        (spans) => !spans.any((span) => _overlap(span, run)),
      );
      if (lane < 0) {
        lane = taken.length;
        taken.add([]);
      }
      taken[lane].add(run);
      lanes[index] = lane;
    }
    return lanes;
  }

  /// The number of lanes [lanes] use.
  static int countOf(List<int> lanes) =>
      lanes.isEmpty ? 0 : lanes.reduce(math.max) + 1;

  /// Whether the spans [a] and [b] share any point, ends included.
  static bool _overlap((double, double) a, (double, double) b) =>
      math.max(a.$1, b.$1) <= math.min(a.$2, b.$2);

  /// The length of [run].
  static double _span((double, double) run) => (run.$2 - run.$1).abs();
}
