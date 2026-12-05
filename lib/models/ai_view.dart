import 'package:fide/models/sub_tab_view.dart';
import 'package:material_ui/material_ui.dart';

/// The views the AI tab shows, one at a time.
enum AiView implements SubTabView {
  /// The chat with the model.
  chat('Chat', Icons.chat_bubble_outline),

  /// The tools FIDE offers the model.
  tools('Tools', Icons.build_outlined);

  const AiView(this.label, this.icon);

  @override
  final String label;

  @override
  final IconData icon;
}
