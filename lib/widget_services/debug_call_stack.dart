import 'package:fide/constants/constants.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/models/outline_kind.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/debugger_notifier.dart';
import 'package:fide/widgets/outline_kind_style.dart';
import 'package:fide/widgets/tree_row.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

/// The stack of [platform]'s paused app, the innermost frame first: each
/// frame's function and place, the one shown highlighted; a click shows
/// another, its variables and its line.
class DebugCallStack extends ConsumerWidget {
  /// Creates the stack's rows.
  const DebugCallStack({super.key, required this.platform});

  /// The platform whose app is paused.
  final FlutterPlatform platform;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final debug = ref.watch(debuggerProvider(platform));
    final root = ref.watch(currentProjectPathProvider);
    final debugger = ref.read(debuggerProvider(platform).notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (index, frame) in debug.frames.indexed)
          TreeRow(
            icon: Icon(OutlineKind.function.icon),
            name: frame.name,
            nameStyle: AppTextStyle.code,
            path: frame.location?.path,
            rootPath: root,
            highlighted: index == debug.selectedFrame,
            trailing: [
              if (frame.location case final at?)
                Text(
                  '${p.basename(at.path)}:${at.line}',
                  style: AppTextStyle.secondary(context),
                ),
            ],
            onTap: frame.location == null
                ? null
                : () => debugger.selectFrame(index),
          ),
      ],
    );
  }
}
