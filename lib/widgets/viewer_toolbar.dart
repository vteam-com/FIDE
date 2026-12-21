import 'package:fide/widgets/button_wrap.dart';
import 'package:fide/widgets/header_bar.dart';
import 'package:material_ui/material_ui.dart';

/// The strip atop a viewer (an image, a sound, an image diff, the
/// previews): its [leading] controls at the start and its [trailing] ones,
/// such as the zoom and the file's facts, at the end; in a narrow editor
/// or panel the trailing group, then each group's own items, wrap onto
/// further lines.
class ViewerToolbar extends StatelessWidget {
  /// Creates the strip of [leading] then [trailing] items.
  const ViewerToolbar({
    super.key,
    required this.leading,
    this.trailing = const [],
  });

  /// Items at the start of the strip.
  final List<Widget> leading;

  /// Items at the end of the strip.
  final List<Widget> trailing;

  @override
  Widget build(BuildContext context) {
    return HeaderBar(
      child: ButtonWrap(
        alignment: WrapAlignment.spaceBetween,
        children: [
          ButtonWrap(children: leading),
          ButtonWrap(children: trailing),
        ],
      ),
    );
  }
}
