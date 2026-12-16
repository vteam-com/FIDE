import 'package:fide/constants/core_constants.dart';
import 'package:fide/providers/open_documents_notifier.dart';
import 'package:fide/providers/saves_hold.dart';
import 'package:fide/services/debouncer.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

/// Runs [action] for the provider building with [ref] once the counters
/// of [revisions] (the open project's saves by default) change and then
/// pause for [AppDuration.saveBurstPause], so a burst of saves runs it
/// once; nothing runs once the provider is disposed or built again.
///
/// While a task holds the saves back ([savesHeld]: an AI reply or task, a
/// `BlockingTask` writing file after file), a pause runs nothing: [action]
/// runs once when the hold ends, for every save made meanwhile.
void whenSavesPause(
  Ref ref,
  void Function() action, {
  Iterable<ProviderListenable<int>>? revisions,
}) {
  final pause = Debouncer(AppDuration.saveBurstPause);
  ref.onDispose(pause.cancel);
  // A pause came while held: run once the hold ends
  var waitsForHold = false;
  void runUnlessHeld() {
    if (ref.read(savesHeld)) {
      waitsForHold = true;
    } else {
      action();
    }
  }

  for (final revision in revisions ?? [savedFilesRevisionProvider]) {
    ref.listen(revision, (_, _) => pause.run(runUnlessHeld));
  }
  ref.listen(savesHeld, (_, isHeld) {
    if (isHeld || !waitsForHold) return;
    waitsForHold = false;
    // Saves made since the pause are counted by this run too
    pause.cancel();
    action();
  });
}
