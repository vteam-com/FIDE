import 'package:fide/constants/constants.dart';
import 'package:fide/models/architecture_layout.dart';
import 'package:fide/providers/persisted_notifier.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// How the Architecture view draws the edges of its folder layers,
/// persisted; see [ArchitectureEdgeStyleNotifier].
final architectureEdgeStyleProvider =
    NotifierProvider<ArchitectureEdgeStyleNotifier, ArchitectureEdgeStyle>(
      ArchitectureEdgeStyleNotifier.new,
    );

/// The Architecture view's elbows or curves choice, persisted to
/// preferences.
class ArchitectureEdgeStyleNotifier
    extends PersistedEnumNotifier<ArchitectureEdgeStyle> {
  /// Starts with elbows, as fCheck draws them; call [load] to restore the
  /// saved choice.
  ArchitectureEdgeStyleNotifier()
    : super(
        ArchitectureEdgeStyle.elbows,
        PrefKeys.architectureEdgeStyle,
        ArchitectureEdgeStyle.values,
      );
}
