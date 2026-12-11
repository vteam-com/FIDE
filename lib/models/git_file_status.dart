import 'package:fide/models/status_tone.dart';

/// A file's state in Git, as `git status --porcelain` reports it, with the
/// badge [symbol] the trees show and the [tone] its changes take.
enum GitFileStatus {
  /// `?`: a new file Git doesn't track.
  untracked('?'),

  /// `A`: added to the staging area.
  added('+', tone: StatusTone.success),

  /// `M`: modified.
  modified('●', tone: StatusTone.warning),

  /// `D`: deleted.
  deleted('-', tone: StatusTone.error),

  /// `R`: renamed, neither an addition nor a deletion.
  renamed('→', tone: StatusTone.info),

  /// `C`: copied from another file, so a file added.
  copied('⧉', tone: StatusTone.success),

  /// `U`: updated but unmerged, a merge conflict to resolve.
  updated('≠', tone: StatusTone.error),

  /// `!`: ignored.
  ignored('!'),

  /// No changes.
  clean('');

  /// Creates a status shown as [symbol], its changes in [tone].
  const GitFileStatus(this.symbol, {this.tone});

  /// The badge symbol of this status; empty when it has no badge.
  final String symbol;

  /// The [StatusTone] of a change, shared with the diff counters so a
  /// file's name and its `+`/`-` counts agree; null for the states that
  /// are no change: untracked, ignored and clean.
  final StatusTone? tone;
}
