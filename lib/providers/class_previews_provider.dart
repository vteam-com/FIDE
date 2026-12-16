import 'package:fide/models/preview_item.dart';
import 'package:fide/models/preview_scope.dart';
import 'package:fide/providers/preview_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// One preview the Preview host renders: its place in the host's list and
/// what it is.
typedef IndexedPreview = ({int index, PreviewItem item});

/// The previews of the file at `path` that build the widget class
/// `className`, while the Preview controller renders that file's previews;
/// empty otherwise. Watching it starts the controller, which follows the
/// selected file and starts the host when that file has previews.
final classPreviewsProvider = Provider.autoDispose
    .family<List<IndexedPreview>, ({String path, String className})>((ref, of) {
      // Only what the previews are made of: the host's logs and status
      // changing rebuild nothing showing them
      final (:scope, :filePath, :scan, :items) = ref.watch(
        previewControllerProvider.select(
          (state) => (
            scope: state.scope,
            filePath: state.filePath,
            scan: state.scan,
            items: state.items,
          ),
        ),
      );
      if (scope != PreviewScope.file || filePath != of.path) {
        return const [];
      }
      final labels = {
        for (final declaration in scan.previews)
          if (declaration.builds(of.className)) declaration.label,
      };
      return [
        for (final (index, item) in items.indexed)
          if (labels.contains(item.function)) (index: index, item: item),
      ];
    });
