import 'package:material_ui/material_ui.dart';

/// The notifiers of CodeForge's text renderer FIDE reaches into, where
/// CodeForge offers no setting: the hover card's position, to keep it
/// closed, and the caret's, to show a light bulb beside it.
///
/// The renderer is private, so they are read by name: should a CodeForge
/// release rename one, [hoverOf] or [caretOf] finds none, and its feature
/// simply goes (`code_forge_renderer_test.dart` fails then).
class CodeForgeRenderer {
  const CodeForgeRenderer._();

  /// The hover card's position notifier of the renderer under [context];
  /// null when none is found.
  static ValueNotifier<Object?>? hoverOf(BuildContext context) =>
      _find(context, (renderer) => renderer.hoverNotifier);

  /// The caret's top left notifier of the renderer under [context], in
  /// the editor's coordinates; null when none is found.
  static ValueNotifier<Offset>? caretOf(BuildContext context) =>
      _find(context, (renderer) => renderer.offsetNotifier);

  /// The [T] [read] gives of the first renderer under [context] holding
  /// one; null when none does.
  static T? _find<T extends Object>(
    BuildContext context,
    Object? Function(dynamic renderer) read,
  ) {
    T? found;
    void visit(Element element) {
      if (found != null) return;
      if (element is LeafRenderObjectElement) {
        try {
          final value = read(element.renderObject);
          if (value is T) found = value;
        } on NoSuchMethodError {
          // Not CodeForge's renderer
        }
      }
      element.visitChildren(visit);
    }

    context.visitChildElements(visit);
    return found;
  }
}
