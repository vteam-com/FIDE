import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:fide/constants/constants.dart';
import 'package:fide/models/audio_clip.dart';
import 'package:fide/models/audio_edit.dart';
import 'package:fide/services/audio_effects.dart';
import 'package:fide/services/audio_file_service.dart';
import 'package:fide/services/audio_playback.dart';
import 'package:fide/services/generations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:logging/logging.dart';

/// Logs the edits that couldn't be written as their sound was left.
final Logger _logger = Logger('AudioEditController');

/// The audio editor's work on one sound file: loading it, the edit made
/// to it, making the sound as edited off the UI isolate once per edit,
/// playing it with a playhead following on the original's waveform, and
/// saving it over the file; the view renders what it tells.
class AudioEditController extends ChangeNotifier {
  /// Creates the controller loading and saving with [_files], playing
  /// with [_playback], its playhead moved by a ticker of [vsync].
  AudioEditController({
    required this._files,
    required this._playback,
    required TickerProvider vsync,
  }) {
    _ticker = vsync.createTicker((_) => _movePlayhead());
  }

  final AudioFileService _files;

  final AudioPlayback _playback;

  /// Moves the playhead every frame while the sound plays.
  late final Ticker _ticker;

  /// The sound loaded, or null while it loads or when it can't be.
  LoadedAudio? get audio => _audio;
  LoadedAudio? _audio;

  /// The changes made to the sound.
  AudioEdit get edit => _edit;
  AudioEdit _edit = AudioEdit.none;

  /// Why the sound couldn't be loaded, or null.
  Object? get error => _error;
  Object? _error;

  /// Whether the edited sound is being made or saved, edits waiting
  /// meanwhile.
  bool get isBusy => _busy;
  bool _busy = false;

  /// Whether the sound is playing, or being made to play.
  bool get isPlaying => _playing;
  bool _playing = false;

  /// Whether the sound plays, past being made: its ring stops then.
  bool get isLive => _playing && !_busy;

  /// Share of the original sound playing, or null when stopped.
  final ValueNotifier<double?> playhead = ValueNotifier(null);

  /// Whether the sound has changes to save.
  bool get canSave =>
      _audio != null && _error == null && !_busy && !_edit.isNone;

  /// Whether [dispose] ran.
  bool _disposed = false;

  /// The plays, so a play ending after another started leaves it be.
  final Generations _plays = Generations();

  /// Time the sound has played, for the playhead.
  final Stopwatch _played = Stopwatch();

  /// The edit the sound playing was made with.
  AudioEdit _playingEdit = AudioEdit.none;

  /// The file loaded, or being loaded.
  String? _path;

  /// The sound made with [_renderedEdit], kept to play or save again.
  AudioClip? _rendered;

  /// The edit [_rendered] was made with.
  AudioEdit? _renderedEdit;

  /// Replaces the edit with [edit], stopping the sound playing.
  void change(AudioEdit edit) {
    if (edit == _edit || _busy) return;
    stop();
    _edit = edit;
    _notify();
  }

  @override
  void dispose() {
    // Leaving the sound writes its edit, as closing a text file does
    unawaited(_saveOnLeave());
    _disposed = true;
    _ticker.dispose();
    playhead.dispose();
    unawaited(_playback.dispose());
    super.dispose();
  }

  /// Loads the sound at [path], dropping the edit once loaded; the sound
  /// shown, if any, stays until then, unless it is another file's.
  Future<void> load(String path) async {
    if (path != _path) {
      stop();
      // Leaving the sound writes its edit, as leaving a text file does
      unawaited(_saveOnLeave());
      _edit = AudioEdit.none;
      _rendered = null;
      _renderedEdit = null;
      _audio = null;
      _error = null;
      _path = path;
      _notify();
    }
    try {
      final audio = await _files.load(
        path,
        peakCount: EditorConfig.audioPeakCount,
      );
      if (_disposed || path != _path) return;
      _audio = audio;
      _edit = AudioEdit.none;
      _rendered = null;
      _renderedEdit = null;
    } on Exception catch (error) {
      if (_disposed || path != _path) return;
      _error = error;
    }
    _notify();
  }

  /// Writes the edited sound over the file, then reloads it; throws when
  /// it can't be written.
  Future<void> save() async {
    final audio = _audio;
    final path = _path;
    if (audio == null || path == null) return;
    stop();
    _setBusy(true);
    try {
      await _files.save(await _render(audio.clip), path);
      // Reloaded only while shown: another sound may be shown by now
      if (!_disposed && path == _path) await load(path);
    } finally {
      _setBusy(false);
    }
  }

  /// Writes the edit made to the sound shown, if any, over its file, as
  /// the sound is left: nothing reloads it, and a failure is logged, as
  /// nothing shows the sound any more. Reads the sound and its edit before
  /// its first wait, so the next sound's load can drop them meanwhile.
  Future<void> _saveOnLeave() async {
    final audio = _audio;
    final path = _path;
    final edit = _edit;
    if (audio == null || path == null || _error != null || edit.isNone) {
      return;
    }
    final rendered = _renderedEdit == edit ? _rendered : null;
    try {
      final clip = audio.clip;
      await _files.save(
        rendered ?? await Isolate.run(() => AudioEffects.apply(clip, edit)),
        path,
      );
    } on ProcessException catch (error) {
      _notSaved(path, error);
    } on IOException catch (error) {
      _notSaved(path, error);
    }
  }

  /// Logs that the edit of the sound at [path] wasn't written, for
  /// [error]: the file stays as it was.
  static void _notSaved(String path, Exception error) {
    _logger.warning('Could not save the edit of $path on leaving: $error');
  }

  /// Stops the sound playing and its playhead.
  void stop() {
    _plays.supersede();
    _playback.stop();
    _stopped();
  }

  /// Plays the edited sound, or stops it when it plays; throws when it
  /// can't be played.
  Future<void> togglePlay() async {
    final audio = _audio;
    if (_playing || audio == null) return stop();
    final play = _plays.start();
    final edit = _edit;
    _playing = true;
    _setBusy(true);
    try {
      final clip = await _render(audio.clip);
      if (!_plays.holds(play)) return;
      _setBusy(false);
      await _playback.play(
        clip,
        onStarted: () {
          _playingEdit = edit;
          _played.start();
          _ticker.start();
        },
      );
    } finally {
      _setBusy(false);
      if (_plays.holds(play)) _stopped();
    }
  }

  /// Puts the playhead where the sound playing is on the original.
  void _movePlayhead() {
    final audio = _audio;
    if (audio == null) return;
    playhead.value = _playingEdit.sourceShareAt(
      _played.elapsed,
      audio.clip.duration,
    );
  }

  /// Tells the listeners, unless disposed.
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// The sound as edited, made off the UI isolate once per edit.
  Future<AudioClip> _render(AudioClip clip) async {
    final edit = _edit;
    final rendered = _rendered;
    if (edit.isNone) return clip;
    if (rendered != null && _renderedEdit == edit) return rendered;
    final made = await Isolate.run(() => AudioEffects.apply(clip, edit));
    if (edit == _edit) {
      _rendered = made;
      _renderedEdit = edit;
    }
    return made;
  }

  /// Marks the sound being made or saved, or done.
  void _setBusy(bool busy) {
    if (_busy == busy) return;
    _busy = busy;
    _notify();
  }

  /// Shows the sound stopped.
  void _stopped() {
    if (_disposed) return;
    _ticker.stop();
    _played
      ..stop()
      ..reset();
    playhead.value = null;
    if (_playing) {
      _playing = false;
      _notify();
    }
  }
}
