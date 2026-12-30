import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/widgets/compact_icon_button.dart';
import 'package:material_ui/material_ui.dart';

/// The outlined text box used by every panel (search, find, filter, AI
/// prompt, commit message), form and prompt dialog, so they share one
/// border, padding and font.
class AppTextField extends StatelessWidget {
  /// Creates a text box editing [controller].
  const AppTextField({
    super.key,
    required this.controller,
    this.focusNode,
    this.hintText,
    this.icon,
    this.clearable = false,
    this.onCleared,
    this.onChanged,
    this.onSubmitted,
    this.minLines,
    this.maxLines = 1,
    this.trailing,
    this.labelText,
    this.readOnly = false,
    this.autofocus = false,
    this.keyboardType,
  });

  /// The room a glyph or a button takes at an end of the box: a square as
  /// tall as the box, where Material would make both larger.
  static const BoxConstraints _slot = BoxConstraints(
    minWidth: AppSize.control,
    minHeight: AppSize.control,
  );

  /// Gap between the trailing widget and the box's border, so a button
  /// such as a `TaskButton` and its ring stay inside it.
  static const EdgeInsets _trailingInset = EdgeInsets.all(AppSpacing.tiny);

  /// Whether the box takes focus when first shown.
  final bool autofocus;

  /// Whether a clear button shows while there is text.
  final bool clearable;

  /// Holds the text.
  final TextEditingController controller;

  /// Focus of the box, for callers that move focus into it.
  final FocusNode? focusNode;

  /// Placeholder shown while empty.
  final String? hintText;

  /// Icon shown before the text.
  final IconData? icon;

  /// The on-screen keyboard to show; the platform default when null.
  final TextInputType? keyboardType;

  /// Name of the field, shown inside it while empty and above it after.
  final String? labelText;

  /// Lines the box grows to before scrolling.
  final int? maxLines;

  /// Lines the box shows while nearly empty.
  final int? minLines;

  /// Called on every edit.
  final ValueChanged<String>? onChanged;

  /// Called after the clear button empties the box.
  final VoidCallback? onCleared;

  /// Called when Enter submits a single-line box.
  final ValueChanged<String>? onSubmitted;

  /// Whether the text can only be set by code, such as a picked folder.
  final bool readOnly;

  /// Widget shown after the text, such as an action button; the clear
  /// button takes its place while it shows.
  final Widget? trailing;
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: controller,
      builder: (_ /*context*/, value, _ /*child*/) => TextField(
        controller: controller,
        focusNode: focusNode,
        autofocus: autofocus,
        readOnly: readOnly,
        keyboardType: keyboardType,
        minLines: minLines,
        maxLines: maxLines,
        style: AppTextStyle.body,
        decoration: InputDecoration(
          labelText: labelText,
          hintText: hintText,
          prefixIcon: icon == null
              ? null
              : Icon(icon, size: AppIconSize.medium),
          suffixIcon: _inset(
            clearable && value.text.isNotEmpty
                ? CompactIconButton(
                    icon: AppIcon.clear,
                    tooltip: AppStrings.clear,
                    onPressed: () {
                      controller.clear();
                      onCleared?.call();
                    },
                  )
                : trailing,
          ),
          isDense: true,
          constraints: const BoxConstraints(minHeight: AppSize.control),
          prefixIconConstraints: _slot,
          suffixIconConstraints: _slot,
          border: OutlineInputBorder(borderRadius: AppRadius.box),
          // A single line sits in the middle of a control's height; one
          // growing with its lines keeps room around them
          contentPadding: EdgeInsets.symmetric(
            horizontal: AppSpacing.large,
            vertical: maxLines == 1 ? AppSpacing.tiny : AppSpacing.medium,
          ),
        ),
        onChanged: onChanged,
        onSubmitted: onSubmitted,
      ),
    );
  }

  /// [child] inset from the box's border; null when there is none.
  static Widget? _inset(Widget? child) =>
      child == null ? null : Padding(padding: _trailingInset, child: child);
}
