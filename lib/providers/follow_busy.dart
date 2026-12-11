import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

/// What [read] takes from [source]'s state, without creating [source]:
/// [none] until something else, such as its panel, creates it. A side
/// panel tab rings its icon and counts its badge with it, so its header
/// never starts the work it shows, such as a project-wide analysis.
///
/// Once [source] exists the follower keeps it, as long as it follows it:
/// a fixed [source] must not be autoDispose, or it would never be
/// dropped. An autoDispose one goes with [watchFollowed], whose provider
/// picks it while it builds and lets it go once it picks another.
Provider<R> follow<T, R>(
  ProviderBase<T> source,
  R Function(T state) read, {
  required R none,
}) => Provider<R>((ref) => watchFollowed(ref, source, read, none: none));

/// What [read] takes from [source]'s state, watched by the provider
/// building with [ref], without creating [source]: [none] until something
/// else creates it, as [follow] does, for a source the provider picks
/// while it builds, such as the open project's member of a family. The
/// provider keeps [source] while it watches it, and lets it go once it
/// picks another, so an autoDispose member of a family, such as the
/// open project's repository, lives on no longer than its project is open.
R watchFollowed<T, R>(
  Ref ref,
  ProviderBase<T> source,
  R Function(T state) read, {
  required R none,
}) => ref.watch(source.exists) ? ref.watch(source.select(read)) : none;

/// A flag following whether [source]'s work runs, as [isBusy] reads it
/// from [source]'s state, through [follow]: false until something else
/// creates [source]. A side panel tab rings its icon with it.
Provider<bool> followBusy<T>(
  ProviderBase<T> source,
  bool Function(T state) isBusy,
) => follow(source, isBusy, none: false);

/// A flag following whether any of [sources] loads, each read through
/// [followBusy], so the flag never creates one: false for a source
/// nothing else created yet. A side panel tab whose work has several
/// sources rings its icon with it.
Provider<bool> followAnyLoading(
  List<ProviderBase<AsyncValue<Object?>>> sources,
) {
  final loading = [
    for (final source in sources)
      followBusy(source, (AsyncValue<Object?> state) => state.isLoading),
  ];
  return Provider<bool>((ref) => loading.any(ref.watch));
}
