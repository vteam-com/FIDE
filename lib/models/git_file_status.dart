import 'package:fide/models/status_tone.dart';
import 'package:material_ui/material_ui.dart';

/// A file's state in Git, as `git status --porcelain` reports it, with the
/// badge [symbol] the trees show, the [tone] its changes take and the
/// [icon] marking a folder.
enum GitFileStatus {
  /// `?`: a new file Git doesn't track.
  untracked('?', icon: Icons.new_releases),

  /// `A`: added to the staging area.
  added('+', tone: StatusTone.success, icon: Icons.add_circle),

  /// `M`: modified.
  modified('●', tone: StatusTone.warning, icon: Icons.edit),

  /// `D`: deleted.
  deleted('-', tone: StatusTone.error, icon: Icons.remove_circle),

  /// `R`: renamed, neither an addition nor a deletion.
  renamed('→', tone: StatusTone.info),

  /// `C`: copied from another file, so a file added.
  copied('⧉', tone: StatusTone.success, icon: Icons.file_copy),

  /// `U`: updated but unmerged, a merge conflict to resolve.
  updated('≠', tone: StatusTone.error, icon: Icons.merge_type),

  /// `!`: ignored.
  ignored('!'),

  /// No changes.
  clean('');

  /// Creates a status shown as [symbol], its changes in [tone], its
  /// folders marked with [icon].
  const GitFileStatus(this.symbol, {this.tone, this.icon});

  /// The badge symbol of this status; empty when it has no badge.
  final String symbol;

  /// The [StatusTone] of a change, shared with the diff counters so a
  /// file's name and its `+`/`-` counts agree; null for the states that
  /// are no change: untracked, ignored and clean.
  final StatusTone? tone;

  /// Small icon marking a folder with this status; null when unmarked, as
  /// renamed, ignored and clean folders are.
  final IconData? icon;
}
