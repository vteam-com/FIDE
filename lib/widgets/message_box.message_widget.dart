part of 'message_box.dart';

/// A message bar in the icon and color of its [type], with a close button
/// and, for tones whose messages are copyable, a copy button; it fades out
/// after the tone's display duration or when closed, then calls [onClose].
class MessageWidget extends StatefulWidget {
  /// Creates a message bar showing [message] in the style of [type].
  const MessageWidget({
    super.key,
    required this.message,
    this.type = StatusTone.info,
    this.onClose,
  });

  /// The text shown.
  final String message;

  /// Called once the message has faded out, to remove it.
  final VoidCallback? onClose;

  /// The tone giving the message its icon, color, duration and buttons.
  final StatusTone type;

  @override
  State<MessageWidget> createState() => _MessageWidgetState();
}

class _MessageWidgetState extends State<MessageWidget> {
  /// Fades the message out once the tone's display duration is over.
  Timer? _autoDismissTimer;

  /// Whether the message is already fading out, so closing it while the
  /// timer fires reports [MessageWidget.onClose] only once.
  bool _dismissing = false;

  /// Whether the message is faded in: false on its first frame, so it
  /// fades in from there, and again once it is dismissed.
  bool _shown = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_dismissing) setState(() => _shown = true);
    });
    _autoDismissTimer = Timer(widget.type.messageDuration, _dismiss);
  }

  @override
  void dispose() {
    _autoDismissTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      opacity: _shown ? 1 : 0,
      duration: AppDuration.messageAnimation,
      curve: Curves.easeInOut,
      onEnd: () {
        if (_dismissing) widget.onClose?.call();
      },
      // Shown in an overlay, outside any Material: this one gives the text
      // the theme's default style (no debug underline) and the buttons
      // their ink
      child: Material(
        type: MaterialType.transparency,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSize.messageMaxWidth,
            ),
            child: Tooltip(
              message: widget.type.messageLabel,
              child: _buildBar(context),
            ),
          ),
        ),
      ),
    );
  }

  /// The bar on the message's fill: its tone's glyph, the message, Copy
  /// when it can be copied, and Close.
  Widget _buildBar(BuildContext context) {
    final backgroundColor = widget.type.color;
    final foregroundColor = AppTheme.onFill(backgroundColor);
    return Container(
      margin: AppPadding.messageMargin,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: AppRadius.box,
        border: Border.all(
          color: foregroundColor.withValues(alpha: AppOpacity.selected),
          width: AppBorderWidth.thin,
        ),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).colorScheme.shadow
                .withValues(alpha: AppOpacity.subtle),
            blurRadius: AppSpacing.tiny,
            offset: const Offset(0, AppSpacing.micro),
          ),
        ],
      ),
      // The bar's buttons read on its fill as its text does
      child: IconButtonTheme(
        data: IconButtonThemeData(
          style: IconButton.styleFrom(foregroundColor: foregroundColor),
        ),
        child: Padding(
          padding: AppPadding.pageContent,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                widget.type.icon,
                color: foregroundColor,
                size: AppIconSize.large,
              ),
              const SizedBox(width: AppSpacing.large),
              Expanded(
                child: Text(
                  widget.message,
                  style: AppTextStyle.body.copyWith(color: foregroundColor),
                ),
              ),
              if (widget.type.messageCopyable) ...[
                const SizedBox(width: AppSpacing.medium),
                CopyButton(
                  text: () => widget.message,
                  tooltip: AppStrings.copyMessage,
                ),
              ],
              const SizedBox(width: AppSpacing.tiny),
              CompactIconButton(
                icon: AppIcon.close,
                onPressed: _dismiss,
                tooltip: AppStrings.close,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Fades the message out, then reports it closed; later calls, from the
  /// close button or the timer, do nothing.
  void _dismiss() {
    if (_dismissing || !mounted) return;
    _dismissing = true;
    _autoDismissTimer?.cancel();
    // Never shown yet: nothing to fade out, so no fade ends to report it
    if (!_shown) return widget.onClose?.call();
    setState(() => _shown = false);
  }
}
