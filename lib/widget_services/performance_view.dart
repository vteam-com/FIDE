import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/app_frame.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/performance_state.dart';
import 'package:fide/models/rebuilt_widget.dart';
import 'package:fide/providers/editor_navigation.dart';
import 'package:fide/providers/performance_notifier.dart';
import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:fide/widgets/empty_label.dart';
import 'package:fide/widgets/facts_label.dart';
import 'package:fide/widgets/frame_chart.dart';
import 'package:fide/widgets/location_row.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The frames recorded of [platform]'s app: their times as a chart, how
/// many are slow, and the widgets of the project rebuilt, for the frame
/// picked in the chart or for all, the most rebuilt first, each opening
/// the line creating it.
class PerformanceView extends ConsumerWidget {
  /// Creates the view of [platform]'s app.
  const PerformanceView({super.key, required this.platform});

  /// The platform whose app is measured.
  final FlutterPlatform platform;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final performance = ref.watch(performanceProvider(platform));
    final frames = performance.frames;
    if (frames.isEmpty) {
      return EmptyLabel(
        performance.isRecording
            ? RunStrings.performanceWaiting
            : RunStrings.performanceNotRecorded,
      );
    }
    final rebuilt = performance.countsRebuilds
        ? performance.rebuilt
        : const <RebuiltWidget>[];
    final root = ref.watch(currentProjectPathProvider);
    return ListView.builder(
      itemCount: rebuilt.length + 1,
      itemBuilder: (_, index) => index == 0
          ? _FramesSummary(
              performance: performance,
              onPicked: ref.read(performanceProvider(platform).notifier).pick,
            )
          : _RebuiltRow(widget: rebuilt[index - 1], rootPath: root),
    );
  }
}

/// The chart of the frames recorded, then what it shows in words.
class _FramesSummary extends StatelessWidget {
  const _FramesSummary({required this.performance, required this.onPicked});

  /// Called with the number of the frame clicked in the chart.
  final ValueChanged<int> onPicked;

  /// The frames, one at least.
  final PerformanceState performance;

  @override
  Widget build(BuildContext context) {
    final facts = _factsOf(performance);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.tiny,
      children: [
        FrameChart(
          frames: performance.frames,
          pickedNumber: performance.pickedNumber,
          onPicked: onPicked,
          semanticsLabel: facts.join(AppStrings.factSeparator),
        ),
        FactsLabel.only(facts),
        Text(
          performance.countsRebuilds
              ? RunStrings.performanceDebugNote
              : RunStrings.performanceProfileNote,
          style: AppTextStyle.secondary(context),
        ),
        if (performance.countsRebuilds && performance.rebuilt.isEmpty)
          const EmptyLabel(RunStrings.performanceNoRebuild),
      ],
    );
  }

  /// What the chart shows: the frame picked, or every one.
  static List<String> _factsOf(PerformanceState performance) {
    if (performance.picked case final AppFrame frame?) {
      return [
        RunStrings.frameNumbered(frame.number),
        RunStrings.frameBuild(_shown(frame.build)),
        RunStrings.frameRaster(_shown(frame.raster)),
      ];
    }
    final frames = performance.frames;
    final longest = frames
        .map((frame) => frame.longest)
        .reduce((a, b) => a > b ? a : b);
    return [
      frames.length.count(RunStrings.frameNoun),
      RunStrings.slowFrames(frames.where((frame) => frame.isSlow).length),
      RunStrings.longestFrame(_shown(longest)),
    ];
  }

  /// [time] in milliseconds, to a tenth.
  static String _shown(Duration time) => RunStrings.milliseconds(
    (time.inMicroseconds / Duration.microsecondsPerMillisecond).toStringAsFixed(
      1,
    ),
  );
}

/// One widget rebuilt and how many times, opening the line creating it.
class _RebuiltRow extends ConsumerWidget {
  const _RebuiltRow({required this.widget, required this.rootPath});

  /// Project root its path is told from.
  final String? rootPath;

  /// The widget and its count.
  final RebuiltWidget widget;

  @override
  Widget build(BuildContext context, WidgetRef ref) => LocationRow(
    icon: const Icon(Icons.widgets_outlined),
    name: [
      widget.name,
      widget.count.count(RunStrings.rebuildNoun),
    ].join(AppStrings.factSeparator),
    path: widget.location.path,
    line: widget.location.line,
    rootPath: rootPath,
    onTap: () => openLocation(ref.read, widget.location),
  );
}
