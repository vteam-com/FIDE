import 'dart:async';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/quality_baseline.dart';
import 'package:fide/providers/open_documents_notifier.dart';
import 'package:fide/providers/project_overview_providers.dart';
import 'package:fide/widgets/badge_status.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// What a task changing the project's files did for its quality score,
/// under the task's outcome: `Quality 82% → 87%`. The score after waits
/// for the quality's analyses, run again once the task's saves pause,
/// showing [AppStrings.pendingValue] meanwhile, or, when none runs within
/// [AppDuration.qualityRecheckWait], takes the score as it is. Nothing
/// when the task wrote no file or the score before it was not known.
class QualityChangeLine extends ConsumerStatefulWidget {
  /// Creates the line telling the change from [baseline].
  const QualityChangeLine(this.baseline, {super.key});

  /// The quality before the task.
  final QualityBaseline baseline;

  @override
  ConsumerState<QualityChangeLine> createState() => _QualityChangeLineState();
}

class _QualityChangeLineState extends ConsumerState<QualityChangeLine> {
  /// Whether the quality's analyses ran since the line showed.
  bool _ranAgain = false;

  /// Whether the score after is known: the analyses ran again and ended,
  /// or none started in time.
  bool _settled = false;

  /// Ends the wait for the analyses to start.
  late final Timer _wait;

  @override
  void initState() {
    super.initState();
    _ranAgain = ref.read(projectQualityBusyProvider);
    _wait = Timer(AppDuration.qualityRecheckWait, _stopWaiting);
    ref.listenManual(projectQualityBusyProvider, (_, busy) => _onBusy(busy));
  }

  @override
  void dispose() {
    _wait.cancel();
    super.dispose();
  }

  /// Takes the score as it is when no analysis started in time.
  void _stopWaiting() {
    if (!_ranAgain && mounted) setState(() => _settled = true);
  }

  /// Settles the score once the analyses that ran again end.
  void _onBusy(bool busy) {
    if (busy) {
      _ranAgain = true;
    } else if (_ranAgain && mounted) {
      setState(() => _settled = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final baseline = widget.baseline;
    final before = baseline.score;
    final wrote =
        ref.watch(savedFilesRevisionProvider) != baseline.savedRevision;
    if (before == null || !wrote) return const SizedBox.shrink();
    final busy = ref.watch(projectQualityBusyProvider);
    final after = ref.watch(projectQualityProvider.select((q) => q?.score));
    final style = AppTextStyle.secondary(context);
    return Row(
      spacing: AppSpacing.medium,
      children: [
        Text(AppStrings.quality, style: style),
        BadgeStatus.score(before),
        Text(QualityStrings.becomes, style: style),
        if (_settled && !busy && after != null)
          BadgeStatus.score(after)
        else
          Text(AppStrings.pendingValue, style: style),
      ],
    );
  }
}
