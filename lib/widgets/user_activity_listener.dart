import 'package:fide/providers/badge_sources.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Reports every key, click, scroll and pointer move over [child] to
/// [userIdleProvider]'s gate, so background work waits for the user to
/// pause; it never consumes an event.
class UserActivityListener extends ConsumerStatefulWidget {
  /// Creates the listener around [child].
  const UserActivityListener({required this.child, super.key});

  /// The content whose interaction counts.
  final Widget child;

  @override
  ConsumerState<UserActivityListener> createState() =>
      _UserActivityListenerState();
}

/// [UserActivityListener]'s state: the keyboard handler it registers.
class _UserActivityListenerState extends ConsumerState<UserActivityListener> {
  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    super.dispose();
  }

  /// Reports a key, leaving it to the app.
  bool _onKey(KeyEvent _) {
    _touch();
    return false;
  }

  /// Tells the gate the user interacts now.
  void _touch() => ref.read(userIdleProvider).touch();

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _touch(),
      onPointerMove: (_) => _touch(),
      onPointerHover: (_) => _touch(),
      onPointerSignal: (_) => _touch(),
      child: widget.child,
    );
  }
}
