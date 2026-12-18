import 'package:fide/models/inspector_node.dart';
import 'package:fide/models/inspector_tree.dart';
import 'package:fide/models/widget_details.dart';
import 'package:flutter/foundation.dart';

/// What the widget inspector shows of the app debugged: an immutable
/// value, replaced on each change.
@immutable
class InspectorState {
  /// Creates the state of an inspector [isAttached] to an app, showing
  /// its [tree] (read again while [isLoading]), the rows [collapsed]
  /// closed, the widget [selectedId] picked with its [details], and
  /// whether the app [isSelecting], a tap there picking a widget.
  const InspectorState({
    this.isAttached = false,
    this.isLoading = false,
    this.isSelecting = false,
    this.tree,
    this.collapsed = const {},
    this.selectedId,
    this.details,
  });

  /// The ids of the widgets whose rows are closed; every other row is
  /// open.
  final Set<String> collapsed;

  /// The properties and layout of the widget picked, once read; null
  /// meanwhile or when none is.
  final WidgetDetails? details;

  /// Whether an app is debugged.
  final bool isAttached;

  /// Whether the tree is being read.
  final bool isLoading;

  /// Whether the app is in its select mode, a tap there picking the
  /// widget under it instead of acting on it.
  final bool isSelecting;

  /// The id of the widget picked; null when none is.
  final String? selectedId;

  /// The widget picked; null when none is or the tree no longer holds it.
  InspectorNode? get selected => switch (selectedId) {
    final id? => tree?.byId(id),
    null => null,
  };

  /// The app's widgets the project's code creates; null until read.
  final InspectorTree? tree;

  @override
  int get hashCode => Object.hash(
    isAttached,
    isLoading,
    isSelecting,
    tree,
    Object.hashAllUnordered(collapsed),
    selectedId,
    details,
  );

  @override
  bool operator ==(Object other) =>
      other is InspectorState &&
      other.isAttached == isAttached &&
      other.isLoading == isLoading &&
      other.isSelecting == isSelecting &&
      other.tree == tree &&
      setEquals(other.collapsed, collapsed) &&
      other.selectedId == selectedId &&
      other.details == details;

  /// This state with the values given replacing its own.
  InspectorState copyWith({
    bool? isLoading,
    bool? isSelecting,
    InspectorTree? tree,
    Set<String>? collapsed,
  }) => InspectorState(
    isAttached: isAttached,
    isLoading: isLoading ?? this.isLoading,
    isSelecting: isSelecting ?? this.isSelecting,
    tree: tree ?? this.tree,
    collapsed: collapsed ?? this.collapsed,
    selectedId: selectedId,
    details: details,
  );

  /// This state with the widget [id] picked, its [details] once read.
  InspectorState selecting(String? id, {WidgetDetails? details}) =>
      InspectorState(
        isAttached: isAttached,
        isLoading: isLoading,
        isSelecting: isSelecting,
        tree: tree,
        collapsed: collapsed,
        selectedId: id,
        details: details,
      );
}
