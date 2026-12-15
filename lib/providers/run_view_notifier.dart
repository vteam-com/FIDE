import 'package:fide/constants/constants.dart';
import 'package:fide/models/run_view.dart';
import 'package:fide/providers/persisted_notifier.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Which view the Run & Debug tab shows, persisted; see
/// [RunViewNotifier].
final runViewProvider = NotifierProvider<RunViewNotifier, RunView>(
  RunViewNotifier.new,
);

/// The Run & Debug tab's Launch or Debug choice, persisted to
/// preferences.
class RunViewNotifier extends PersistedEnumNotifier<RunView> {
  /// Starts on Launch; call [load] to restore the saved choice.
  RunViewNotifier() : super(RunView.launch, PrefKeys.runView, RunView.values);
}
