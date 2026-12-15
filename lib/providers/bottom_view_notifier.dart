import 'package:fide/constants/constants.dart';
import 'package:fide/models/bottom_view.dart';
import 'package:fide/providers/persisted_notifier.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Which view the bottom panel shows, persisted; see
/// [BottomViewNotifier].
final bottomViewProvider = NotifierProvider<BottomViewNotifier, BottomView>(
  BottomViewNotifier.new,
);

/// The bottom panel's Terminal or Output choice, persisted to
/// preferences.
class BottomViewNotifier extends PersistedEnumNotifier<BottomView> {
  /// Starts on the terminal; call [load] to restore the saved choice.
  BottomViewNotifier()
    : super(BottomView.terminal, PrefKeys.bottomView, BottomView.values);
}
