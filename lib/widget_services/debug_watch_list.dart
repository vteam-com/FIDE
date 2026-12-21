import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/debug_variable.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/providers/debugger_notifier.dart';
import 'package:fide/providers/watch_expressions_notifier.dart';
import 'package:fide/services/debug_values.dart';
import 'package:fide/widget_services/debug_variable_tree.dart';
import 'package:fide/widgets/app_text_field.dart';
import 'package:fide/widgets/compact_icon_button.dart';
import 'package:fide/widgets/empty_label.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The watch expressions, kept per project, each with its value where
/// [platform]'s app is paused, opening on its fields as a variable does,
/// with its Remove button; the field atop adds one.
class DebugWatchList extends ConsumerStatefulWidget {
  /// Creates the list.
  const DebugWatchList({super.key, required this.platform});

  /// The platform whose app evaluates the expressions.
  final FlutterPlatform platform;

  @override
  ConsumerState<DebugWatchList> createState() => _DebugWatchListState();
}

class _DebugWatchListState extends ConsumerState<DebugWatchList> {
  /// The expression being typed.
  final TextEditingController _expression = TextEditingController();

  @override
  void dispose() {
    _expression.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final expressions = ref.watch(watchExpressionsProvider);
    final values = ref.watch(
      debuggerProvider(widget.platform).select((d) => d.watches),
    );
    final watches = ref.read(watchExpressionsProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: AppPadding.panelContent,
          child: AppTextField(
            controller: _expression,
            hintText: RunStrings.addWatchExpression,
            icon: AppIcon.add,
            onSubmitted: (text) {
              watches.add(text);
              _expression.clear();
            },
          ),
        ),
        if (expressions.isEmpty)
          const EmptyLabel(RunStrings.noWatchExpressions)
        else
          DebugVariableTree(
            platform: widget.platform,
            variables: [
              for (final expression in expressions)
                values[expression] ??
                    DebugVariable(expression, DebugValues.unavailable),
            ],
            actionsOf: (watch) => [
              CompactIconButton(
                icon: AppIcon.remove,
                tooltip: RunStrings.removeExpression,
                onPressed: () => watches.remove(watch.name),
              ),
            ],
          ),
      ],
    );
  }
}
