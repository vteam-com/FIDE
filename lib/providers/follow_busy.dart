import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

/// What [read] takes from [source]'s state, without creating [source]:
/// [none] until something else, such as its panel, creates it. A side
/// panel tab rings its icon and counts its badge with it, so its header
/// never starts the work it shows, such as a project-wide analysis.
///
/// [source] must not be autoDispose: once it exists, the follower keeps it.
Provider<R> follow<T, R>(
  ProviderBase<T> source,
  R Function(T state) read, {
  required R none,
}) => Provider<R>((ref) => watchFollowed(ref, source, read, none: none));

/// What [read] takes from [source]'s state, watched by the provider
/// building with [ref], without creating [source]: [none] until something
/// else creates it, as [follow] does, for a source the provider picks
/// while it builds, such as the open project's member of a family.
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
