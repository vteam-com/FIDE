import 'package:flutter/rendering.dart';

import 'package:material_ui/material_ui.dart';

/// Selects across paragraphs that each hold whole lines of one text, such
/// as an output panel's blocks: a selection spanning several copies as
/// their lines, one after another, where Flutter's own delegate would
/// glue the last line of each paragraph to the first of the next.
class LineBlocksSelectionDelegate extends StaticSelectionContainerDelegate {
  @override
  SelectedContent? getSelectedContent() {
    final selections = [
      for (final selectable in selectables)
        if (selectable.getSelectedContent() case final content?)
          content.plainText,
    ];
    if (selections.isEmpty) return null;
    return SelectedContent(plainText: selections.join('\n'));
  }
}
