import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:fide/providers/provider_read.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

/// The tasks holding back the work saves start (`whenSavesPause`'s), each
/// by a token of its own; kept, and emptied when the project changes.
final savesHoldProvider = NotifierProvider<SavesHold, Set<Object>>(
  SavesHold.new,
);

/// Whether a task holds back the work saves start: the project's
/// analyses and Git's reads wait for the hold to end, then run once.
final ProviderListenable<bool> savesHeld = savesHoldProvider.select(
  (holders) => holders.isNotEmpty,
);

/// Holds back the work the open project's saves start while a task
/// writes its files, an AI reply or task or a `BlockingTask`, so writing
/// file after file doesn't rerun every analysis at each pause, taking
/// the CPU from the task and the local AI model: the saves made meanwhile
/// rerun each analysis once, when the last hold ends.
class SavesHold extends Notifier<Set<Object>> {
  /// Starts with nothing held; a project switch ends every hold, as the
  /// analyses start over for the new project.
  @override
  Set<Object> build() {
    ref.listen(openProjectPath, (previous, next) {
      if (previous != next) state = const {};
    });
    return const {};
  }

  /// Holds back the work saves start until the release returned is
  /// called, which ends this hold alone and does nothing past its first
  /// call or once the project changed.
  void Function() hold() {
    final holder = Object();
    state = {...state, holder};
    return () {
      if (ref.mounted && state.contains(holder)) {
        state = {...state}..remove(holder);
      }
    };
  }
}

/// Runs [work] with the work saves start held back ([SavesHold.hold])
/// through [read], released however [work] ends.
Future<T> whileSavesHeld<T>(
  ProviderRead read,
  Future<T> Function() work,
) async {
  final release = read(savesHoldProvider.notifier).hold();
  try {
    return await work();
  } finally {
    release();
  }
}
