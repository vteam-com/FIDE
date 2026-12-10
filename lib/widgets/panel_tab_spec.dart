import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

/// What a side panel shows under one of its tabs and flags on the tab's
/// header; the tab's key, label, icon and shortcut are the enum value's.
/// Adding a tab is adding its enum value and its spec.
class PanelTabSpec<T extends Enum> {
  /// Count of pending items flagged on the tab's header; null for a tab
  /// without a badge.
  final ProviderListenable<int>? badge;

  /// Whether work done waits to go out, such as commits to push, flagged
  /// as a green dot on the tab's header; null for a tab without one.
  final ProviderListenable<bool>? dot;

  /// Builds the panel shown under the tab.
  final Widget Function() build;

  /// Whether the panel's work, which can outlast the panel, is running,
  /// ringing the tab's icon so it shows from the other tabs; null for a
  /// tab that never rings. The ring shows whether the tab is selected or
  /// not, so the panel draws no bar for that work. Watching it must not
  /// start that work: a source that works once created is read through
  /// `followBusy`.
  final ProviderListenable<bool>? busy;

  /// The tab.
  final T tab;

  /// Creates the spec of [tab].
  const PanelTabSpec(
    this.tab, {
    required this.build,
    this.badge,
    this.busy,
    this.dot,
  });

  /// The count flagged on the tab's header, watched through [ref]; zero
  /// for a tab without a badge.
  int badgeCount(WidgetRef ref) {
    final badge = this.badge;
    return badge == null ? 0 : ref.watch(badge);
  }

  /// Whether the tab's header wears the green dot, watched through [ref];
  /// false for a tab without [dot].
  bool hasDot(WidgetRef ref) {
    final dot = this.dot;
    return dot != null && ref.watch(dot);
  }

  /// Whether the tab's header rings its icon, watched through [ref];
  /// false for a tab without [busy].
  bool isBusy(WidgetRef ref) {
    final busy = this.busy;
    return busy != null && ref.watch(busy);
  }
}
