import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:fide/providers/settable.dart';

/// Declares a [SettableProvider] starting at [initial], and again each time
/// the open project changes, so a value about one project never shows in
/// the next.
SettableProvider<T> projectSettable<T>(T initial) => settableProvider<T>((ref) {
  ref.watch(currentProjectPathProvider);
  return initial;
});
