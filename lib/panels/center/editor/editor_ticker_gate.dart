import 'package:material_ui/material_ui.dart';

/// Runs the tickers of [child], a code editor, only while it has the
/// keyboard focus and the app is active: CodeForge's caret blink never
/// stops and repaints the whole editor every frame, so its tickers pause
/// while the caret isn't visible.
class EditorTickerGate extends StatefulWidget {
  /// Creates the gate around [child].
  const EditorTickerGate({super.key, required this.child});

  /// The editor whose tickers the gate pauses.
  final Widget child;

  @override
  State<EditorTickerGate> createState() => _EditorTickerGateState();
}

class _EditorTickerGateState extends State<EditorTickerGate> {
  bool _appIsActive = true;

  bool _hasFocus = false;

  late final AppLifecycleListener _lifecycleListener;

  @override
  void initState() {
    super.initState();
    _lifecycleListener = AppLifecycleListener(
      onStateChange: (state) {
        final isActive = state == AppLifecycleState.resumed;
        if (mounted && isActive != _appIsActive) {
          setState(() => _appIsActive = isActive);
        }
      },
    );
  }

  @override
  void dispose() {
    _lifecycleListener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    onFocusChange: (hasFocus) => setState(() => _hasFocus = hasFocus),
    child: TickerMode(enabled: _hasFocus && _appIsActive, child: widget.child),
  );
}
