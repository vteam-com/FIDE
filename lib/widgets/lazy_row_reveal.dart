import 'package:fide/constants/constants.dart';
import 'package:material_ui/material_ui.dart';

/// The alignment of a row [revealLazyRow] scrolls to the middle of its
/// list.
const double lazyRowCentered = 0.5;

/// How many times [revealLazyRow] jumps near a row not built yet.
const int lazyRowRevealAttempts = 3;

/// Once the current frame is laid out, scrolls the row [key] marks into
/// view at [alignment] in the lazy list [controller] scrolls. The list
/// builds only the rows on screen, so a row far off it is first jumped
/// near, by its share of the list ([indexOf] of [rowCount], read at each
/// frame, as rows may change meanwhile; a negative index when the row is
/// gone), up to [attemptsLeft] times, until it is built; nothing once
/// [isMounted] turns false.
void revealLazyRow({
  required GlobalKey key,
  required ScrollController controller,
  required int Function() indexOf,
  required int Function() rowCount,
  required bool Function() isMounted,
  double alignment = 0,
  int attemptsLeft = lazyRowRevealAttempts,
}) {
  WidgetsBinding.instance.addPostFrameCallback((_ /* timeStamp */) {
    if (!isMounted()) return;
    final rowContext = key.currentContext;
    if (rowContext != null) {
      Scrollable.ensureVisible(
        rowContext,
        alignment: alignment,
        duration: AppDuration.editorScroll,
      );
      return;
    }
    final index = indexOf();
    final count = rowCount();
    if (index < 0 || count == 0 || attemptsLeft == 0) return;
    if (!controller.hasClients) return;
    // Rows are about one height: the row sits at its share of the list
    final position = controller.position;
    final extent = position.maxScrollExtent + position.viewportDimension;
    position.jumpTo(
      (extent * index / count).clamp(0, position.maxScrollExtent),
    );
    revealLazyRow(
      key: key,
      controller: controller,
      indexOf: indexOf,
      rowCount: rowCount,
      isMounted: isMounted,
      alignment: alignment,
      attemptsLeft: attemptsLeft - 1,
    );
  });
}
