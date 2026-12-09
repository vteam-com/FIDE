import 'dart:io';

/// Plays sounds with the desktop's own player, as the desktop shell does.
abstract interface class SoundPlayer {
  /// Starts playing the WAV file [file] with the desktop's own player;
  /// the process exits when the sound ends, and killing it stops the sound.
  Future<Process> playSound(String file);
}
