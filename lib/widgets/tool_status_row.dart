import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/models/tool_version.dart';
import 'package:fide/widgets/compact_text_button.dart';
import 'package:fide/widgets/message_box.dart';
import 'package:fide/widgets/status_indicator.dart';
import 'package:material_ui/material_ui.dart';

/// Where a tool the app needs stands (Flutter, Git, Ollama…): its status
/// in its [tone], then the [action] getting it ready, when there is one.
class ToolStatusRow extends StatelessWidget {
  /// Creates the row telling [label] in [tone], [action] after it.
  const ToolStatusRow({
    super.key,
    required this.tone,
    required this.label,
    this.action,
  });

  /// Creates the status of the required tool [name]: its [version] when
  /// [available], else an Install button opening [installInstructions].
  ToolStatusRow.required({
    super.key,
    required String name,
    required bool available,
    required String? version,
    required String installInstructions,
  }) : tone = available ? StatusTone.success : StatusTone.error,
       label =
           '$name: ${available ? version ?? unknownVersion : AppStrings.notFound}',
       action = available
           ? null
           : Builder(
               builder: (context) => CompactTextButton(
                 label: AppStrings.install,
                 onPressed: () => MessageBox.showDetails(
                   context,
                   title: Text(AppStrings.installName(name)),
                   content: Text(installInstructions),
                 ),
               ),
             );

  /// What gets the tool ready, such as Install; none when null.
  final Widget? action;

  /// The tool's status, such as its version.
  final String label;

  /// How the status reads: success when the tool is ready.
  final StatusTone tone;

  @override
  Widget build(BuildContext context) {
    final action = this.action;
    return Row(
      spacing: AppSpacing.medium,
      children: [
        Flexible(child: StatusIndicator.tone(tone, label: label)),
        ?action,
      ],
    );
  }
}
