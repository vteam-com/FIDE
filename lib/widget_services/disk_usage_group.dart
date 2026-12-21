import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/byte_size.dart';
import 'package:fide/models/readable_error.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/widgets/empty_label.dart';
import 'package:fide/widgets/status_indicator.dart';
import 'package:fide/widgets/titled_group.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// A group of the Packages tab's Disk Usage: its [title] then the total
/// [totalOf] reads from [usage] once measured, over the rows [rowsOf]
/// builds; [PackageStrings.measuring] until first measured, the last rows
/// kept while measured again, as the tab's ring shows it, and the failure
/// when it fails.
class DiskUsageGroup<T> extends StatelessWidget {
  /// Creates the group [title] of [usage].
  const DiskUsageGroup({
    super.key,
    required this.title,
    required this.usage,
    required this.totalOf,
    required this.rowsOf,
  });

  /// The group's rows.
  final List<Widget> Function(T usage) rowsOf;

  /// What the group measures.
  final String title;

  /// The bytes the group takes in all.
  final int Function(T usage) totalOf;

  /// The measure, as its provider holds it.
  final AsyncValue<T> usage;

  @override
  Widget build(BuildContext context) {
    final measured = usage.value;
    return TitledGroup(
      measured == null
          ? title
          : [
              title,
              totalOf(measured).readableSize,
            ].join(AppStrings.factSeparator),
      children: usage.when(
        skipLoadingOnReload: true,
        data: rowsOf,
        loading: () => const [EmptyLabel(PackageStrings.measuring)],
        error: (error, _) => [
          StatusIndicator.tone(
            StatusTone.error,
            label: ReadableError.failed(PackageStrings.measureDiskUsage, error),
          ),
        ],
      ),
    );
  }
}
