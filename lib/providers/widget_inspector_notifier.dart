import 'dart:async';
import 'dart:io';

import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/models/inspector_state.dart';
import 'package:fide/models/inspector_tree.dart';
import 'package:fide/models/set_toggle.dart';
import 'package:fide/providers/debugger_notifier.dart';
import 'package:fide/providers/editor_navigation.dart';
import 'package:fide/providers/left_panel_tab.dart';
import 'package:fide/providers/panel_actions.dart';
import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:fide/providers/selected_platform_notifier.dart';
import 'package:fide/providers/ui_state_providers.dart';
import 'package:fide/services/generations.dart';
import 'package:fide/services/vm_widget_inspector.dart';
import 'package:fide/services/widget_inspector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';

/// Connects the widget inspector to the VM service at a `ws://` address
/// of the app built from the project at the root given.
typedef InspectorConnector = Future<WidgetInspector> Function(
  String uri,
  String projectRoot,
);

/// How the widget inspector connects to an app:
/// [VmWidgetInspector.connect]; tests give a fake.
final inspectorConnectorProvider = Provider<InspectorConnector>(
  (_ /*ref*/) => VmWidgetInspector.connect,
);

/// Each platform's widget inspector, as each platform debugs its own app;
/// see [WidgetInspectorNotifier]. Kept once created, so the tree read
/// outlives the panes showing it.
final widgetInspectorProvider =
    NotifierProvider.family<
      WidgetInspectorNotifier,
      InspectorState,
      FlutterPlatform
    >(WidgetInspectorNotifier.new);

/// The widget inspector of the app [platform]'s Debug action runs: it
/// attaches once the app runs and reads the widgets the project's code
/// creates, again after each hot reload, restart or route change.
///
/// A widget picked in FIDE's tree is marked in the app and its source
/// line shown in the editor; one tapped in the app in its select mode is
/// picked in the tree, the Run & Debug tab shown, and its source line
/// shown; the editor's caret on a line creating a widget picks it, in the
/// tree and the app, so the code and the screen point at each other.
class WidgetInspectorNotifier extends Notifier<InspectorState> {
  /// Creates the inspector of [platform]'s app.
  WidgetInspectorNotifier(this.platform);

  static final Logger _logger = Logger('WidgetInspectorNotifier');

  /// The platform whose app this inspector inspects.
  final FlutterPlatform platform;

  /// Superseded by each attach and detach.
  final Generations _attaches = Generations();

  /// Superseded by each read of the tree.
  final Generations _reads = Generations();

  /// Superseded by each widget picked.
  final Generations _picks = Generations();

  final List<StreamSubscription<Object?>> _subscriptions = [];

  WidgetInspector? _inspector;

  /// Whether the editor is being moved to a widget's line, the caret's
  /// moves meanwhile being FIDE's, not the user's.
  bool _showingSource = false;

  /// Waits for the app's changes to settle before reading its tree.
  Timer? _settle;

  @override
  InspectorState build() {
    final target = debugTargetProvider(platform);
    ref.listen(target, (_, uri) => unawaited(_attach(uri)));
    ref.listen(editorCursorLineProvider, (_, _) => unawaited(_followCaret()));
    ref.onDispose(() => unawaited(_close()));
    // An app debugged before the inspector was first read
    if (ref.read(target) case final uri?) {
      Future.microtask(() => _attach(uri));
    }
    return const InspectorState();
  }

  /// Picks the widget [id]: marks it in the app, reads its details and
  /// shows the line creating it in the editor.
  Future<void> pick(String id) async {
    if (id == state.selectedId) return;
    await _pick(id, showSource: true, markInApp: true);
  }

  /// Reads the app's widget tree again, keeping the widget picked when
  /// the tree still holds it.
  Future<void> refresh() async {
    final inspector = _inspector;
    if (inspector == null) return;
    _settle?.cancel();
    final read = _reads.start();
    state = state.copyWith(isLoading: true);
    final root = await inspector.tree();
    if (!_isCurrent(inspector) || !_reads.holds(read)) return;
    final tree = root == null ? null : InspectorTree(root);
    final picked = state.selectedId;
    final kept = picked != null && tree?.byId(picked) != null;
    state = InspectorState(
      isAttached: true,
      isSelecting: state.isSelecting,
      tree: tree,
      collapsed: state.collapsed,
      selectedId: kept ? picked : null,
      details: kept ? state.details : null,
    );
    if (state.selectedId case final id?) await _readDetails(id);
  }

  /// Turns the app's select mode [on] or off: while on, a tap in the app
  /// picks the widget under it instead of acting on it.
  Future<void> setSelectMode({required bool on}) async {
    final inspector = _inspector;
    if (inspector == null) return;
    state = state.copyWith(isSelecting: on);
    await inspector.setSelectMode(on: on);
  }

  /// Opens or closes the row of the widget [id].
  void toggle(String id) =>
      state = state.copyWith(collapsed: {...state.collapsed}..toggle(id));

  /// Attaches to the VM service at [uri] of the app to inspect, after
  /// closing the connection before; detaches when null.
  Future<void> _attach(String? uri) async {
    final attach = _attaches.start();
    await _close();
    if (!ref.mounted || !_attaches.holds(attach)) return;
    state = const InspectorState();
    final root = ref.read(openProjectPath);
    if (uri == null || root == null) return;
    final WidgetInspector inspector;
    try {
      inspector = await ref.read(inspectorConnectorProvider)(uri, root);
    } on IOException catch (e) {
      _logger.warning('Inspector not attached to $uri: $e');
      return;
    }
    if (!ref.mounted || !_attaches.holds(attach)) {
      await inspector.dispose();
      return;
    }
    _inspector = inspector;
    _subscriptions.addAll([
      inspector.changes.listen((_) => _changed()),
      inspector.selections.listen((id) => unawaited(_pickedInApp(id))),
      inspector.selectModes.listen(
        (on) => state = state.copyWith(isSelecting: on),
      ),
    ]);
    state = const InspectorState(isAttached: true);
    await refresh();
  }

  /// Reads the tree again once the app's changes settle.
  void _changed() {
    _settle?.cancel();
    _settle = Timer(AppDuration.inspectorSettle, () => unawaited(refresh()));
  }

  /// Closes the connection, leaving the app running.
  Future<void> _close() async {
    final inspector = _inspector;
    _inspector = null;
    _settle?.cancel();
    _reads.supersede();
    _picks.supersede();
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    _subscriptions.clear();
    await inspector?.dispose();
  }

  /// Picks the first widget the line at the editor's caret creates, unless
  /// the widget picked is one of them.
  Future<void> _followCaret() async {
    if (_showingSource) return;
    final path = ref.read(selectedFileProvider)?.path;
    final created = path == null
        ? const []
        : state.tree?.createdAt(path, ref.read(editorCursorLineProvider)) ??
              const [];
    if (created.isEmpty || created.any((n) => n.id == state.selectedId)) {
      return;
    }
    await _pick(created.first.id, showSource: false, markInApp: true);
  }

  /// Whether [inspector] is still the one attached.
  bool _isCurrent(WidgetInspector inspector) =>
      ref.mounted && inspector == _inspector;

  /// Picks the widget [id], opening the rows holding it; marks it in the
  /// app when [markInApp], then reads its details, and shows the line
  /// creating it in the editor when [showSource].
  Future<void> _pick(
    String id, {
    required bool showSource,
    required bool markInApp,
  }) async {
    final inspector = _inspector;
    final tree = state.tree;
    if (inspector == null || tree == null) return;
    final pick = _picks.start();
    state = InspectorState(
      isAttached: true,
      isLoading: state.isLoading,
      isSelecting: state.isSelecting,
      tree: tree,
      collapsed: state.collapsed.difference(tree.ancestorsOf(id).toSet()),
      selectedId: id,
    );
    if (showSource) {
      if (tree.byId(id)?.location case final location?) {
        _showingSource = true;
        try {
          await openFileAtLine(
            ref.read,
            location.path,
            location.line,
            column: location.column,
          );
        } finally {
          _showingSource = false;
        }
      }
    }
    if (!_isCurrent(inspector) || !_picks.holds(pick)) return;
    if (markInApp) await inspector.select(id);
    await _readDetails(id);
  }

  /// Picks the widget [id] the user tapped in the app, showing it in the
  /// Run & Debug tab on its platform, from whichever tab and platform
  /// show.
  Future<void> _pickedInApp(String id) async {
    if (id == state.selectedId || state.tree?.byId(id) == null) return;
    showLeftPanelTab(ref.read, LeftPanelTab.run);
    unawaited(ref.read(selectedPlatformProvider.notifier).select(platform));
    // Already marked there, by the tap
    await _pick(id, showSource: true, markInApp: false);
  }

  /// Reads the details of the widget [id], shown while it stays picked.
  Future<void> _readDetails(String id) async {
    final inspector = _inspector;
    if (inspector == null) return;
    final pick = _picks.current;
    final details = await inspector.details(id);
    if (!_isCurrent(inspector) || !_picks.holds(pick)) return;
    if (state.selectedId != id) return;
    state = state.selecting(id, details: details);
  }
}
