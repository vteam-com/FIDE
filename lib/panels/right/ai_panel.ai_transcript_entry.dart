import 'package:fide/constants/constants.dart';
import 'package:fide/models/chat_message.dart';
import 'package:fide/models/relative_time.dart';
import 'package:fide/panels/right/ai_reply_text.dart';
import 'package:fide/widgets/message_box.dart';
import 'package:fide/widgets/outlined_surface.dart';
import 'package:fide/widgets/surface_padding.dart';
import 'package:material_ui/material_ui.dart';

/// One full-width entry of the AI panel's transcript, laid out like a
/// terminal session: the user's prompt in an outlined box, model replies
/// as Markdown after a dot, and progress steps as dimmed lines.
///
/// Hovering shows when it was added and a button copying its text.
class AiTranscriptEntry extends StatefulWidget {
  /// Creates the entry showing [message], the code spans of a reply
  /// linked to their places when [linksCode].
  const AiTranscriptEntry({
    super.key,
    required this.message,
    this.linksCode = true,
  });

  /// Whether a reply's code spans link to the places they name; false for
  /// a reply streaming in.
  final bool linksCode;

  /// The message shown.
  final ChatMessage message;

  @override
  State<AiTranscriptEntry> createState() => _AiTranscriptEntryState();
}

class _AiTranscriptEntryState extends State<AiTranscriptEntry> {
  bool _isHovering = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _isHovering = true),
      onExit: (_) => setState(() => _isHovering = false),
      child: Stack(
        children: [
          _buildContent(),
          // Laid out even while hidden, so the entry is at least as tall
          // as the toolbar, which a one-line step would otherwise clip
          Align(
            alignment: Alignment.topRight,
            // Its size kept, not its clicks, while hidden
            child: Visibility(
              visible: _isHovering,
              maintainSize: true,
              maintainAnimation: true,
              maintainState: true,
              child: _buildToolbar(),
            ),
          ),
        ],
      ),
    );
  }

  /// The message, shaped by who wrote it.
  Widget _buildContent() {
    final message = widget.message;
    final colorScheme = Theme.of(context).colorScheme;
    if (message.isUser) {
      return SizedBox(
        width: double.infinity,
        child: OutlinedSurface(
          padding: SurfacePadding.dense,
          child: Text(message.content, style: AppTextStyle.body),
        ),
      );
    }
    if (message.isProgress) {
      return _buildMarked(
        colorScheme.onSurfaceVariant,
        Text(message.content, style: AppTextStyle.secondary(context)),
      );
    }
    return _buildMarked(
      colorScheme.primary,
      AiReplyText(reply: message.content, linksCode: widget.linksCode),
    );
  }

  /// [child] after a dot in [markerColor], as a terminal marks each step.
  Widget _buildMarked(Color markerColor, Widget child) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.medium,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.tiny),
          child: Icon(
            Icons.circle,
            size: AppIconSize.small,
            color: markerColor,
          ),
        ),
        Expanded(child: child),
      ],
    );
  }

  /// When the message was added and the button copying it, kept out of
  /// text selections.
  Widget _buildToolbar() {
    final timestamp = widget.message.timestamp;
    return SelectionContainer.disabled(
      child: OutlinedSurface(
        padding: SurfacePadding.none,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.tiny,
          children: [
            if (timestamp != null)
              Padding(
                padding: const EdgeInsets.only(left: AppSpacing.medium),
                child: Text(
                  timestamp.timeAgo(),
                  style: AppTextStyle.secondary(context),
                ),
              ),
            CopyButton(text: () => widget.message.content),
          ],
        ),
      ),
    );
  }
}
