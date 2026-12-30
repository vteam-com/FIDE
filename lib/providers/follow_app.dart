import 'dart:async';

import 'package:fide/services/app_attachment.dart';
import 'package:fide/services/app_session.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

/// Keeps [app] on the app run whose address [target] tells, null while none
/// runs: calls [attach] with it now, when one runs already, and each time
/// it changes, then closes [app] with [ref].
void followApp(
  Ref ref,
  ProviderListenable<String?> target,
  AppAttachment<AppSession> app,
  Future<void> Function(String? uri) attach,
) {
  ref.listen(target, (_, uri) => unawaited(attach(uri)));
  ref.onDispose(() => unawaited(app.dispose()));
  // An app run before its follower was first read
  if (ref.read(target) case final uri?) Future.microtask(() => attach(uri));
}
